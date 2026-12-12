# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Exercise marker ownership through the real hide/revert CLI in a temporary home."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/aosp17/hide_test_trees_aosp17.py'


class MarkerOwnershipTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='cat-s22-markers-')
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.root = self.home / 'aosp17'
        for rel in ('cts/existing test', 'cts/new-test', 'platform_testing', 'development'):
            (self.root / rel).mkdir(parents=True)
        self.record = self.home / 'logs/aosp17/find-ignore.list'
        self.existing = self.root / 'cts/existing test/.find-ignore'
        self.created = self.root / 'cts/new-test/.find-ignore'

    def run_script(self, *args):
        env = dict(os.environ, HOME=str(self.home), USERPROFILE=str(self.home))
        result = subprocess.run([sys.executable, str(SCRIPT), *args], env=env,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_existing_marker_survives_repeat_and_revert(self):
        self.existing.write_bytes(b'owner marker\n')
        self.run_script()
        self.run_script()
        self.assertTrue(self.created.exists())
        self.assertNotIn('cts/existing test', self.record.read_text().splitlines())
        self.run_script('revert')
        self.assertEqual(self.existing.read_bytes(), b'owner marker\n')
        self.assertFalse(self.created.exists())
        self.assertFalse(self.record.exists())

    def test_legacy_record_does_not_prove_ownership(self):
        self.existing.touch()
        self.record.parent.mkdir(parents=True)
        self.record.write_text('cts/existing test\n')
        self.run_script('revert')
        self.assertTrue(self.existing.exists())

    def test_user_modified_marker_is_preserved(self):
        self.run_script()
        self.created.write_bytes(b'user took over\n')
        self.run_script('revert')
        self.assertEqual(self.created.read_bytes(), b'user took over\n')

    def test_missing_owned_marker_is_harmless(self):
        self.run_script()
        self.created.unlink()
        self.run_script('revert')
        self.assertFalse(self.record.exists())


if __name__ == '__main__':
    unittest.main()
