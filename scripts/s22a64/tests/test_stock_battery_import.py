# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Private input containment/failure checks; no firmware fixtures or phone access."""
import os
import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / 's22a64_install_stock_battery.py'
spec = importlib.util.spec_from_file_location('stock_battery', SOURCE)
battery = importlib.util.module_from_spec(spec)
spec.loader.exec_module(battery)


def can_symlink():
    # Windows needs a privilege for symlinks; skip those tests without it.
    with tempfile.TemporaryDirectory() as directory:
        try:
            os.symlink(directory, os.path.join(directory, 'link'), target_is_directory=True)
        except OSError:
            return False
    return True


class BatteryImportChecks(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name)
        self.root = self.base / 'source'
        module = self.root / 'device/cat/s22a64/battery/Android.bp'
        module.parent.mkdir(parents=True)
        module.write_text('// synthetic module\n')
        self.data = b'\x7fELF\x01\x01' + bytes(12) + b'\x28\x00' + bytes(44)
        self.pin = patch.object(battery, 'EXPECTED_SHA256', hashlib.sha256(self.data).hexdigest())
        self.pin.start()
        self.addCleanup(self.pin.stop)
        self.dest = self.root / battery.DEST

    def test_validate_only_then_idempotent_apply(self):
        battery.import_binary(self.root, self.data)
        self.assertFalse(self.dest.parent.exists())
        battery.import_binary(self.root, self.data, True)
        before = self.dest.stat().st_mtime_ns
        battery.import_binary(self.root, self.data, True)
        self.assertEqual(self.dest.read_bytes(), self.data)
        self.assertEqual(self.dest.stat().st_mtime_ns, before)

    def test_corruption_writes_nothing(self):
        with self.assertRaisesRegex(ValueError, 'SHA256'):
            battery.import_binary(self.root, self.data + b'corrupt', True)
        self.assertFalse(self.dest.parent.exists())

    def test_wrong_elf_architecture_despite_matching_hash(self):
        data = bytearray(self.data)
        data[4] = 2
        with patch.object(battery, 'EXPECTED_SHA256', hashlib.sha256(data).hexdigest()):
            with self.assertRaisesRegex(ValueError, 'ARM32'):
                battery.import_binary(self.root, data, True)
        self.assertFalse(self.dest.parent.exists())

    def test_existing_edit_is_not_overwritten(self):
        self.dest.parent.mkdir()
        self.dest.write_bytes(b'local edit')
        with self.assertRaisesRegex(ValueError, 'differs'):
            battery.import_binary(self.root, self.data, True)
        self.assertEqual(self.dest.read_bytes(), b'local edit')

    @unittest.skipUnless(can_symlink(), 'symlinks need a privilege here')
    def test_internal_symlink_is_rejected(self):
        redirected = self.root / 'redirected'
        redirected.mkdir()
        self.dest.parent.symlink_to(redirected, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, 'Symlink'):
            battery.import_binary(self.root, self.data, True)
        self.assertEqual(list(redirected.iterdir()), [])

    @unittest.skipUnless(can_symlink(), 'symlinks need a privilege here')
    def test_external_symlink_is_rejected(self):
        redirected = self.base / 'outside'
        redirected.mkdir()
        self.dest.parent.symlink_to(redirected, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, 'escapes'):
            battery.import_binary(self.root, self.data, True)
        self.assertEqual(list(redirected.iterdir()), [])

    def test_missing_binary_in_vendor_image_is_reported(self):
        image = self.base / 'vendor.img'
        image.write_bytes(b'not an image')
        done = battery.subprocess.CompletedProcess(
            [], 0, stdout=b'', stderr=b'/bin/vm_bms: File not found by ext2_lookup')
        argv = ['prog', '--root', str(self.root), '--stock-vendor', str(image)]
        with patch.object(battery.sys, 'argv', argv), \
                patch.object(battery.subprocess, 'run', return_value=done):
            with self.assertRaisesRegex(ValueError, 'Cannot read /bin/vm_bms.*not found'):
                battery.main()
        self.assertFalse(self.dest.parent.exists())


if __name__ == '__main__':
    unittest.main()
