# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
import io
from pathlib import Path
import stat
import sys
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).parents[1]))
import audit_release


class AdbKeyArchiveTests(unittest.TestCase):
    def check(self, data, symlink):
        buffer = io.BytesIO()
        info = zipfile.ZipInfo('ROOT/adb_keys')
        info.create_system = 3
        info.external_attr = ((stat.S_IFLNK if symlink else stat.S_IFREG) | 0o644) << 16
        with zipfile.ZipFile(buffer, 'w') as archive:
            archive.writestr(info, data)
        with zipfile.ZipFile(buffer) as archive:
            audit_release.check_adb_key_entry(archive, archive.getinfo(info.filename))

    def test_standard_runtime_link_is_not_key_material(self):
        self.check('/product/etc/security/adb_keys', True)

    def test_nonempty_regular_key_file_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Embedded ADB key'):
            self.check('test public key material', False)

    def test_unexpected_link_target_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Unexpected ADB key symlink'):
            self.check('/system/hidden-trusted-key.pub', True)


if __name__ == '__main__':
    unittest.main()
