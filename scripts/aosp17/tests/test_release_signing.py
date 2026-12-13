# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
import importlib.util
import gzip
import io
from pathlib import Path
import tempfile
import ssl
import unittest
import zipfile

spec = importlib.util.spec_from_file_location('release_signing', Path(__file__).parents[1] / 'sign_release.py')
signing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(signing)


class ReleasePlanTests(unittest.TestCase):
    def make_archive(self, path, variant='user'):
        with zipfile.ZipFile(path, 'w') as archive:
            archive.writestr('SYSTEM/build.prop', 'ro.system.build.type=' + variant + '\nro.debuggable=0\nro.secure=1\n')
            archive.writestr('META/apkcerts.txt',
                'name="SystemUI.apk" certificate="build/target/product/security/platform.x509.pem" private_key="build/target/product/security/platform.pk8"\n'
                'name="ims.apk" certificate="PRESIGNED" private_key=""\n')
            archive.writestr('META/apexkeys.txt',
                'name="com.android.art.apex" private_key="art.pem" container_certificate="art.x509.pem"\n'
                'name="vendor.apex" private_key="PRESIGNED" container_certificate="PRESIGNED"\n')

    def test_platform_identity_and_apex_payload_both_replaced(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'input.zip'
            self.make_archive(source)
            result = signing.plan(source, Path('/private/keys'))
        self.assertIn('platform', result['required_roles'])
        self.assertIn('apex.com.android.art', result['required_roles'])
        self.assertIn('apex_payload.com.android.art', result['required_roles'])
        self.assertNotEqual(result['apex_overrides'][0]['container_role'], result['apex_overrides'][0]['payload_role'])
        self.assertIn('--extra_apex_payload_key', result['arguments'])
        self.assertEqual(result['presigned_preserved'], ['ims.apk', 'vendor.apex'])
        self.assertNotIn('ims.apk=/private/keys/releasekey', result['arguments'])

    def test_userdebug_is_not_relabelled_as_release(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'input.zip'
            self.make_archive(source, 'userdebug')
            with self.assertRaisesRegex(ValueError, 'real user'):
                signing.plan(source, Path('/private/keys'))

    def test_nonstandard_keys_do_not_collide_by_basename(self):
        self.assertNotEqual(signing.certificate_role('a/foo.x509.pem'), signing.certificate_role('b/foo.x509.pem'))

    def test_unsafe_metadata_package_name_rejected(self):
        with self.assertRaises(ValueError):
            signing.fields(b'name="../escape.apk" certificate="PRESIGNED"')

    def test_unresolved_external_signing_key_rejected(self):
        with self.assertRaises(ValueError):
            signing.certificate_role('EXTERNAL')

    def test_missing_certificate_is_not_presigned(self):
        with self.assertRaises(ValueError):
            signing.certificate_role('')

    def test_missing_security_properties_are_not_assumed_safe(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'input.zip'
            self.make_archive(source)
            incomplete = Path(directory) / 'incomplete.zip'
            with zipfile.ZipFile(source) as original, zipfile.ZipFile(incomplete, 'w') as archive:
                for name in original.namelist():
                    archive.writestr(name, 'ro.system.build.type=user\n' if name == 'SYSTEM/build.prop' else original.read(name))
            with self.assertRaisesRegex(ValueError, 'Insecure user'):
                signing.plan(incomplete, Path('/private/keys'))

    def test_unused_metadata_does_not_create_test_keys_or_merge_used_groups(self):
        data = (b'name="Used.apk" certificate="source/identity.x509.pem"\n'
                b'name="UnusedSame.apk" certificate="source/identity.x509.pem"\n'
                b'name="UnusedTest.apk" certificate="tests/missing.x509.pem"\n')
        result = signing.plan_metadata(data, b'', Path('/private/keys'), {'Used.apk'}, set())
        self.assertEqual(result['apk_key_mappings']['tests/missing'], 'releasekey')
        self.assertEqual(result['apk_key_mappings']['source/identity'],
                         signing.certificate_role('source/identity.x509.pem'))
        self.assertNotIn(signing.certificate_role('tests/missing.x509.pem'), result['required_roles'])

    def test_installed_package_without_metadata_rejected(self):
        with self.assertRaisesRegex(ValueError, 'missing signing metadata'):
            signing.plan_metadata(b'', b'', Path('/private/keys'), {'Unknown.apk'}, set())

    def test_inventory_preserves_whole_presigned_apex_and_decompresses_apk(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['deapexer', 'debugfs_static', 'fsck.erofs']:
                (root / name).touch()
            apex = io.BytesIO()
            with zipfile.ZipFile(apex, 'w') as archive:
                archive.writestr('apex_payload.img', b'not a filesystem; must remain opaque')
            source = root / 'source.zip'
            with zipfile.ZipFile(source, 'w') as archive:
                archive.writestr('META/apexkeys.txt', 'name="vendor.apex" container_certificate="PRESIGNED"\n')
                archive.writestr('SYSTEM/apex/vendor.apex', apex.getvalue())
                archive.writestr('SYSTEM/app/A/A.apk.gz', gzip.compress(b'APK bytes'))
            seen = []
            with zipfile.ZipFile(source) as archive:
                apks, apexes = signing.package_inventory(archive, root,
                    lambda name, path, label: seen.append((name, path.read_bytes())))
        self.assertEqual(apks, {'A.apk'})
        self.assertEqual(apexes, {'vendor.apex'})
        self.assertEqual(seen, [('A.apk', b'APK bytes')])

    def test_missing_original_installed_certificate_is_not_silently_skipped(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'source.zip'
            self.make_archive(source)
            result = signing.plan(source, Path('/private/keys'))
            result['inventory_apk_names'] = ['SystemUI.apk', 'ims.apk']
            with self.assertRaisesRegex(ValueError, 'Missing original APK certificate'):
                signing.validate_original_certificates(result, Path(directory))

    def test_certificate_alias_cannot_split_into_different_release_roles(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / 'source.zip'
            with zipfile.ZipFile(source, 'w') as archive:
                archive.writestr('META/apkcerts.txt',
                    'name="A.apk" certificate="first.x509.pem"\n'
                    'name="B.apk" certificate="alias.x509.pem"\n')
            # Identity grouping only needs equal DER bytes, not private keys.
            public = ssl.DER_cert_to_PEM_cert(b'opaque certificate identity fixture')
            (root / 'first.x509.pem').write_text(public)
            (root / 'alias.x509.pem').write_text(public)
            result = {'source': str(source), 'inventory_apk_names': ['A.apk', 'B.apk'],
                      'apk_key_mappings': {'first': 'platform', 'alias': 'releasekey'}}
            with self.assertRaisesRegex(ValueError, 'Identical original certificate'):
                signing.validate_original_certificates(result, root)


if __name__ == '__main__':
    unittest.main()
