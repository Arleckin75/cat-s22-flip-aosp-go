# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Importer failure/containment checks using synthetic inputs, no stock files."""
import os
import contextlib
import hashlib
import importlib.util
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / 's22a64_install_stock_keys.py'
spec = importlib.util.spec_from_file_location('stock_keys', SOURCE)
keys = importlib.util.module_from_spec(spec)
spec.loader.exec_module(keys)


def can_symlink():
    # Windows needs a privilege for symlinks; skip those tests without it.
    with tempfile.TemporaryDirectory() as directory:
        try:
            os.symlink(directory, os.path.join(directory, 'link'), target_is_directory=True)
        except OSError:
            return False
    return True


class ImportChecks(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.root = self.base / 'source'
        self.stock = self.base / 'stock'
        product = self.root / 'device/cat/s22a64/aosp_cat_s22a64_hwkeys.mk'
        product.parent.mkdir(parents=True)
        product.write_text('# synthetic product\n')
        self.hashes = {}
        for rel in keys.FILES:
            data = (b'\x7fELF\x01\x01' + bytes(12) + b'\x28\x00' + rel.encode()
                    if rel.startswith(('bin/', 'lib/')) else b'# synthetic init\n')
            path = self.stock / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            self.hashes[rel] = hashlib.sha256(data).hexdigest()
        self.dest = self.root / keys.DEST

    def run_import(self, apply=True):
        argv = ['importer', '--root', str(self.root), '--stock-vendor', str(self.stock)]
        if apply:
            argv.append('--apply')
        with patch.object(keys, 'FILES', self.hashes), patch('sys.argv', argv):
            with contextlib.redirect_stdout(io.StringIO()):
                keys.main()

    def test_validate_only_and_idempotent_apply(self):
        self.run_import(False)
        self.assertFalse(self.dest.exists())
        self.run_import()
        before = {p: p.stat().st_mtime_ns for p in self.dest.rglob('*') if p.is_file()}
        self.run_import()
        self.assertEqual(before, {p: p.stat().st_mtime_ns for p in before})

    def test_bad_last_hash_writes_nothing(self):
        (self.stock / list(self.hashes)[-1]).write_bytes(b'changed')
        with self.assertRaisesRegex(RuntimeError, 'Unexpected V30 input'):
            self.run_import()
        self.assertFalse(self.dest.exists())

    def test_existing_edit_is_preserved_and_no_partial_import(self):
        existing = self.dest / 'manifest.xml'
        existing.parent.mkdir(parents=True)
        existing.write_bytes(b'local edit')
        with self.assertRaisesRegex(RuntimeError, 'Existing private input differs'):
            self.run_import()
        self.assertEqual(existing.read_bytes(), b'local edit')
        self.assertEqual(list(self.dest.iterdir()), [existing])

    @unittest.skipUnless(can_symlink(), 'symlinks need a privilege here')
    def test_internal_symlink_parent_is_rejected(self):
        redirected = self.root / 'redirected'
        redirected.mkdir()
        self.dest.symlink_to(redirected, target_is_directory=True)
        with self.assertRaisesRegex(RuntimeError, 'Symlink in destination'):
            self.run_import()
        self.assertEqual(list(redirected.iterdir()), [])

    @unittest.skipUnless(can_symlink(), 'symlinks need a privilege here')
    def test_external_symlink_parent_is_rejected(self):
        redirected = self.base / 'outside'
        redirected.mkdir()
        self.dest.symlink_to(redirected, target_is_directory=True)
        with self.assertRaisesRegex(RuntimeError, 'Destination escapes'):
            self.run_import()
        self.assertEqual(list(redirected.iterdir()), [])

    def test_elf_architecture_must_match_even_with_valid_hash(self):
        rel = next(iter(self.hashes))
        data = bytearray((self.stock / rel).read_bytes())
        data[4] = 2  # ELF64 is not the V30 ARM32 input.
        (self.stock / rel).write_bytes(data)
        self.hashes[rel] = hashlib.sha256(data).hexdigest()
        with self.assertRaisesRegex(RuntimeError, 'Expected little-endian ARM32 ELF'):
            self.run_import()
        self.assertFalse(self.dest.exists())


if __name__ == '__main__':
    unittest.main()
