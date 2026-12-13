#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Verify actual signed APK/APEX contents against the source signing plan."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile

import sign_release


def digest(path):
    result = hashlib.sha256()
    with path.open('rb') as stream:
        for data in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(data)
    return result.hexdigest()


def certificate_digests(output):
    return set(re.findall(r'certificate SHA-256 digest:\s*([0-9a-fA-F]{64})', output))


def check_adb_key_entry(archive, info):
    # ZIP symlinks store their target as nonempty entry data, not a public key.
    # Any real static target named adb_keys is checked separately by the scan.
    if stat.S_ISLNK(info.external_attr >> 16):
        target = archive.read(info).decode('utf-8')
        if target not in {'/product/etc/security/adb_keys', '/data/misc/adb/adb_keys'}:
            raise ValueError('Unexpected ADB key symlink target: ' + info.filename)
    elif info.file_size:
        raise ValueError('Embedded ADB key found: ' + info.filename)


def run(command, environment):
    result = subprocess.run(list(map(str, command)), capture_output=True, text=True,
                            stdin=subprocess.DEVNULL, env=environment)
    if result.returncode:
        raise ValueError('Verification failed: ' + str(command[0]) + '\n' + result.stdout[-2000:] + result.stderr[-2000:])
    return result.stdout


def properties(archive):
    result = {}
    for name in ['SYSTEM/build.prop', 'SYSTEM/system/build.prop', 'SYSTEM/etc/prop.default', 'ROOT/default.prop']:
        if name in archive.namelist():
            for line in archive.read(name).decode().splitlines():
                if '=' in line and not line.startswith('#'):
                    key, value = line.split('=', 1)
                    result[key] = value
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('signed', type=Path)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--plan', type=Path, required=True)
    parser.add_argument('--keys', type=Path, required=True)
    parser.add_argument('--host-tools', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    if args.report.exists():
        parser.error('Refusing to overwrite an existing audit report')
    for source in [args.signed, args.source, args.plan]:
        if args.report.resolve() == source.resolve():
            parser.error('Report must not overwrite an input')
    if args.report.resolve().is_relative_to(args.keys.resolve()):
        parser.error('Reports must remain outside the private key directory')
    plan = json.loads(args.plan.read_text())
    manifest = json.loads((args.keys / 'public-manifest.json').read_text())['keys']
    if plan.get('inventory_apk_names') is None or plan.get('inventory_apex_names') is None:
        parser.error('Exact source inventory is required')
    environment = dict(os.environ)
    tools = args.host_tools.resolve()
    environment['PATH'] = str(tools) + os.pathsep + environment.get('PATH', '')
    expected_hashes = {}
    checked_apks, checked_apexes = [], []
    preserved = []
    apex_roles = {r['name']: r for r in plan['apex_overrides']}
    with zipfile.ZipFile(args.source) as original:
        apk_data = original.read('META/apkcerts.txt')
        apex_data = original.read('META/apexkeys.txt')
        if hashlib.sha256(apk_data + b'\0' + apex_data).hexdigest() != plan['source_metadata_sha256']:
            raise ValueError('Source metadata differs from signing plan')
        apk_records = {r['name']: r for r in sign_release.fields(apk_data)}
        apex_records = {r['name']: r for r in sign_release.fields(apex_data)}

        def remember_apk(name, path, label):
            if apk_records[name]['certificate'] == 'PRESIGNED':
                expected_hashes[label] = digest(path)

        def remember_apex(name, path, transport, label):
            if apex_records[name]['container_certificate'] == 'PRESIGNED':
                expected_hashes[label] = digest(transport)

        source_apks, source_apexes = sign_release.package_inventory(original, tools, remember_apk, remember_apex)
    if source_apks != set(plan['inventory_apk_names']) or source_apexes != set(plan['inventory_apex_names']):
        raise ValueError('Source package inventory differs from signing plan')

    def check_container(path, role):
        output = run([tools / 'apksigner', 'verify', '--print-certs', path], environment)
        found = {value.lower() for value in certificate_digests(output)}
        if role and found != {manifest[role]['certificate_sha256']}:
            raise ValueError('Unexpected certificate for ' + role)
        if not found:
            raise ValueError('No verified signing certificate')

    def check_apk(name, path, label):
        certificate = apk_records[name]['certificate']
        if certificate == 'PRESIGNED':
            if digest(path) != expected_hashes[label]:
                raise ValueError('PRESIGNED APK changed: ' + label)
            role = None
            preserved.append(label)
        else:
            role = plan['apk_key_mappings'][certificate.removesuffix('.x509.pem')]
        check_container(path, role)
        checked_apks.append({'path': label, 'role': role or 'PRESIGNED'})

    def check_apex(name, path, transport, label):
        if apex_records[name]['container_certificate'] == 'PRESIGNED':
            if digest(transport) != expected_hashes[label]:
                raise ValueError('PRESIGNED APEX changed: ' + label)
            check_container(path, None)
            preserved.append(label)
            checked_apexes.append({'path': label, 'role': 'PRESIGNED'})
            return
        record = apex_roles[name]
        check_container(path, record['container_role'])
        if transport != path:
            check_container(transport, record['container_role'])
        payload_role = record['payload_role']
        if payload_role is None:
            raise ValueError('Independent payload verification not implemented for mixed PRESIGNED payload: ' + name)
        with tempfile.TemporaryDirectory(prefix='cat-s22-apex-verify-') as directory:
            temporary = Path(directory)
            expected_key = temporary / 'expected.avbpubkey'
            key = args.keys.resolve() / (payload_role + '.pem')
            run([tools / 'avbtool', 'extract_public_key', '--key', key, '--output', expected_key], environment)
            with zipfile.ZipFile(path) as container:
                if container.read('apex_pubkey') != expected_key.read_bytes():
                    raise ValueError('Unexpected APEX payload public key: ' + name)
                payload = temporary / 'apex_payload.img'
                with container.open('apex_payload.img') as source, payload.open('wb') as destination:
                    shutil.copyfileobj(source, destination)
            run([tools / 'avbtool', 'verify_image', '--image', payload, '--key', key], environment)
        checked_apexes.append({'path': label, 'container_role': record['container_role'], 'payload_role': payload_role})

    with zipfile.ZipFile(args.signed) as signed:
        actual = properties(signed)
        if actual.get('ro.build.type', actual.get('ro.system.build.type')) != 'user':
            raise ValueError('Not a user image')
        for key, value in {'ro.secure': '1', 'ro.debuggable': '0', 'ro.adb.secure': '1'}.items():
            if actual.get(key) != value:
                raise ValueError('Unsafe or missing property: ' + key)
        tags = {key: value for key, value in actual.items() if key.endswith('.build.tags')}
        if not tags or any(value != 'release-keys' for value in tags.values()):
            raise ValueError('Unreleased build tags')
        for name in signed.namelist():
            if Path(name).name == 'su':
                raise ValueError('su found in signed archive: ' + name)
            if Path(name).name == 'adb_keys':
                check_adb_key_entry(signed, signed.getinfo(name))
        signed_apks, signed_apexes = sign_release.package_inventory(signed, tools, check_apk, check_apex)
        if source_apks != signed_apks or source_apexes != signed_apexes:
            raise ValueError('Package inventory changed during signing')
    report = {'format': 1, 'signed_sha256': digest(args.signed), 'source_metadata_sha256': plan['source_metadata_sha256'],
              'apks': checked_apks, 'apexes': checked_apexes, 'presigned_unchanged': preserved,
              'properties': {key: actual[key] for key in actual if key in ['ro.build.type', 'ro.system.build.type',
                             'ro.secure', 'ro.debuggable', 'ro.adb.secure'] or key.endswith('.build.tags')}}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print('Verified APKs:', len(checked_apks), 'APEXes:', len(checked_apexes), 'PRESIGNED unchanged:', len(preserved))
    print('Signature/property audit passed; image extraction, VINTF and phone tests remain separate.')


if __name__ == '__main__':
    main()
