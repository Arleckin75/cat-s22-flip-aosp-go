#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Plan or run AOSP target-files signing; never flashes or generates private keys."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import ssl
import subprocess
import tempfile
import zipfile

STANDARD = {'platform', 'shared', 'media', 'networkstack', 'sdk_sandbox', 'bluetooth', 'nfc'}
PRESIGNED = {'PRESIGNED', ''}


def fields(data):
    result = []
    for line in data.decode('utf-8').splitlines():
        if not line.strip() or line.lstrip().startswith('#'):
            continue
        record = dict(token.split('=', 1) for token in shlex.split(line))
        name = record.get('name', '')
        if not name or Path(name).name != name or '\\' in name or name in {'.', '..'}:
            raise ValueError('Unsafe or missing package name')
        result.append(record)
    return result


def certificate_role(source):
    if not source.endswith('.x509.pem'):
        raise ValueError('Expected an unsigned certificate path: ' + source)
    stem = Path(source).name.removesuffix('.x509.pem')
    if stem in {'testkey', 'devkey', 'releasekey'}:
        return 'releasekey'
    if stem in STANDARD:
        return stem
    stem = re.sub('[^A-Za-z0-9._-]', '_', stem)[:50]
    return 'apk.' + stem + '.' + hashlib.sha256(source.encode()).hexdigest()[:10]


def validate_original_certificates(result, source_root):
    """Prevent silent mac_permissions skips or conflicting aliases in AOSP signing."""
    with zipfile.ZipFile(result['source']) as archive:
        records = fields(archive.read('META/apkcerts.txt'))
    active = set(result['inventory_apk_names'] or [])
    required = {r['certificate'].removesuffix('.x509.pem') for r in records
                if r['name'] in active and r.get('certificate') != 'PRESIGNED'}
    identities = {}
    certificate_hashes = {}
    for source, role in result['apk_key_mappings'].items():
        path = source_root / (source + '.x509.pem')
        if not path.is_file():
            if source in required:
                raise ValueError('Missing original APK certificate under --source-root: ' + source)
            continue
        fingerprint = hashlib.sha256(ssl.PEM_cert_to_DER_cert(path.read_text())).hexdigest()
        if fingerprint in identities and identities[fingerprint] != role:
            raise ValueError('Identical original certificate mapped to different release roles: ' + source)
        identities[fingerprint] = role
        certificate_hashes[source] = fingerprint
    return certificate_hashes


def package_inventory(archive, host_tools, inspect_apk=None, inspect_apex=None):
    """Include APKs in resignable APEX payloads; PRESIGNED APEXes stay intact."""
    names = archive.namelist()
    preserved_apexes = {r['name'] for r in fields(archive.read('META/apexkeys.txt'))
                       if r.get('container_certificate') == 'PRESIGNED'}
    apks = {Path(n.removesuffix('.gz')).name for n in names
            if n.endswith(('.apk', '.apk.gz'))}
    apexes = set()
    tools = Path(host_tools).resolve()
    environment = dict(os.environ)
    environment['PATH'] = str(tools) + os.pathsep + environment.get('PATH', '')
    if inspect_apk:
        for name in sorted(names):
            if not name.endswith(('.apk', '.apk.gz')):
                continue
            with tempfile.TemporaryDirectory(prefix='cat-s22-apk-inventory-') as directory:
                apk = Path(directory) / 'package.apk'
                with archive.open(name) as source, apk.open('wb') as destination:
                    if name.endswith('.gz'):
                        with gzip.GzipFile(fileobj=source) as decompressed:
                            shutil.copyfileobj(decompressed, destination)
                    else:
                        shutil.copyfileobj(source, destination)
                inspect_apk(Path(name.removesuffix('.gz')).name, apk, name)
    for name in sorted(names):
        if not name.endswith(('.apex', '.capex')):
            continue
        apex_name = Path(name).name.removesuffix('.capex').removesuffix('.apex') + '.apex'
        apexes.add(apex_name)
        for tool in ['deapexer', 'debugfs_static', 'fsck.erofs']:
            if not (tools / tool).is_file():
                raise ValueError('APEX inventory needs host tool: ' + tool)
        with tempfile.TemporaryDirectory(prefix='cat-s22-apex-inventory-') as directory:
            temporary = Path(directory)
            apex = temporary / 'package.apex'
            with archive.open(name) as source, apex.open('wb') as destination:
                shutil.copyfileobj(source, destination)
            transport = apex
            with zipfile.ZipFile(apex) as container:
                if 'original_apex' in container.namelist():
                    decompressed = temporary / 'original.apex'
                    with container.open('original_apex') as source, decompressed.open('wb') as destination:
                        shutil.copyfileobj(source, destination)
                    apex = decompressed
            if inspect_apex:
                inspect_apex(apex_name, apex, transport, name)
            if apex_name in preserved_apexes:
                continue
            payload = temporary / 'payload'
            result = subprocess.run([str(tools / 'deapexer'),
                                     '--debugfs_path', str(tools / 'debugfs_static'),
                                     '--fsckerofs_path', str(tools / 'fsck.erofs'),
                                     'extract', str(apex), str(payload)],
                                    capture_output=True, text=True, env=environment)
            if result.returncode:
                raise ValueError('Cannot inventory ' + name + ': ' + result.stderr[-3000:])
            apks.update(p.name for p in payload.rglob('*.apk') if p.is_file())
            if inspect_apk:
                for apk in sorted(payload.rglob('*.apk')):
                    if apk.is_file():
                        inspect_apk(apk.name, apk, name + '!' + apk.relative_to(payload).as_posix())
    return apks, apexes


def plan(target_files, keys, host_tools=None):
    with zipfile.ZipFile(target_files) as archive:
        apk_data = archive.read('META/apkcerts.txt')
        apex_data = archive.read('META/apexkeys.txt')
        properties = {}
        for name in ['SYSTEM/build.prop', 'SYSTEM/system/build.prop', 'SYSTEM/etc/prop.default', 'ROOT/default.prop']:
            if name in archive.namelist():
                for line in archive.read(name).decode().splitlines():
                    if '=' in line and not line.startswith('#'):
                        key, value = line.split('=', 1)
                        properties[key] = value
        if properties.get('ro.build.type', properties.get('ro.system.build.type')) != 'user':
            raise ValueError('Release signing requires a real user build')
        if properties.get('ro.debuggable') != '0' or properties.get('ro.secure') != '1':
            raise ValueError('Insecure user build properties')
        active_apks, active_apexes = (package_inventory(archive, host_tools)
                                     if host_tools else (None, None))
    result = plan_metadata(apk_data, apex_data, keys, active_apks, active_apexes)
    result.update(source=str(target_files.resolve()), build_type='user')
    return result


def plan_metadata(apk_data, apex_data, keys, active_apks=None, active_apexes=None):
    """Derive key roles before images exist; this alone does not validate a build."""
    mappings = {}
    presigned = []
    roles = {'releasekey'}
    extra_apex = []
    arguments = ['-o', '-d', str(keys)]
    apk_records = fields(apk_data)
    apex_records = fields(apex_data)
    if active_apks is not None:
        unknown = active_apks - {r['name'] for r in apk_records}
        if unknown:
            raise ValueError('Installed APKs missing signing metadata: ' + ', '.join(sorted(unknown)))
    if active_apexes is not None:
        unknown = active_apexes - {r['name'] for r in apex_records}
        if unknown:
            raise ValueError('Installed APEXes missing signing metadata: ' + ', '.join(sorted(unknown)))
    active_certificates = {r.get('certificate', '') for r in apk_records
                           if active_apks is None or r['name'] in active_apks}
    for record in apk_records:
        certificate = record.get('certificate', '')
        if certificate == 'PRESIGNED':
            if active_apks is None or record['name'] in active_apks:
                presigned.append(record['name'])
            continue
        role = certificate_role(certificate)
        # AOSP metadata contains uninstalled test modules too. Map only their
        # unused certificate groups to an existing key, so AOSP's password
        # scan does not require missing source-tree keys or new test identities.
        # A certificate shared with an installed APK keeps its dedicated role.
        if certificate not in active_certificates:
            role = 'releasekey'
        roles.add(role)
        mappings[certificate.removesuffix('.x509.pem')] = role
    for source, role in sorted(mappings.items()):
        arguments += ['-k', source + '=' + str(keys / role)]
    for record in apex_records:
        name = record['name']
        if active_apexes is not None and name not in active_apexes:
            continue
        container = record.get('container_certificate', '')
        if not container:
            raise ValueError('Missing APEX container certificate: ' + name)
        if container == 'PRESIGNED':
            presigned.append(name)
            continue
        stem = name.removesuffix('.apex').removesuffix('.capex')
        if not re.fullmatch('[A-Za-z0-9][A-Za-z0-9._-]{0,80}', stem):
            raise ValueError('Unsafe APEX name')
        role = 'apex.' + stem
        roles.add(role)
        arguments += ['-e', name + '=' + str(keys / role)]
        payload = record.get('private_key', '')
        if not payload:
            raise ValueError('Missing APEX payload key: ' + name)
        payload_role = None
        if payload not in PRESIGNED:
            payload_role = 'apex_payload.' + stem
            roles.add(payload_role)
            arguments += ['--extra_apex_payload_key', name + '=' + str(keys / (payload_role + '.pem'))]
        extra_apex.append({'name': name, 'container_role': role, 'payload_role': payload_role,
                           'payload_resigned': payload not in PRESIGNED})
    return {'format': 1,
            'source_metadata_sha256': hashlib.sha256(apk_data + b'\0' + apex_data).hexdigest(),
            'inventory_apk_names': sorted(active_apks) if active_apks is not None else None,
            'inventory_apex_names': sorted(active_apexes) if active_apexes is not None else None,
            'required_roles': sorted(roles), 'apk_key_mappings': mappings,
            'apex_overrides': extra_apex, 'presigned_preserved': sorted(set(presigned)),
            'arguments': arguments}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('target_files', type=Path)
    parser.add_argument('--keys', type=Path, required=True)
    parser.add_argument('--plan', type=Path, required=True)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--signer', type=Path)
    parser.add_argument('--host-tools', type=Path, help='Host bin directory for exact APK/APEX inventory; inferred from --signer during execution')
    parser.add_argument('--source-root', type=Path, help='Matching AOSP source tree, required for execution and original certificate replacement')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if args.execute and not args.source_root:
        parser.error('Execution requires --source-root so AOSP can replace original certificate references')
    if args.source_root and not (args.source_root / 'build/make/core/Makefile').is_file():
        parser.error('--source-root must be the matching AOSP source tree')
    if args.plan.resolve() == args.target_files.resolve():
        parser.error('Plan must not overwrite the source archive')
    if args.plan.resolve().is_relative_to(args.keys.resolve()):
        parser.error('Plan must not be written into the private key directory')
    if args.output and args.output.resolve().is_relative_to(args.keys.resolve()):
        parser.error('Signed archives must stay outside the private key directory')
    host_tools = args.host_tools or (args.signer.resolve().parent if args.execute and args.signer else None)
    result = plan(args.target_files, args.keys.resolve(), host_tools)
    if args.source_root:
        result['source_root'] = str(args.source_root.resolve())
        result['original_certificate_sha256'] = validate_original_certificates(result, args.source_root.resolve())
    args.plan.parent.mkdir(parents=True, exist_ok=True)
    args.plan.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print('Required key roles: ' + ', '.join(result['required_roles']))
    print('Preserved presigned packages: ' + str(len(result['presigned_preserved'])))
    if not args.execute:
        print('Plan only; no signing or phone commands executed.')
        return
    if not args.signer or not args.signer.is_file() or not args.output:
        parser.error('Execution requires --signer and --output')
    if result['inventory_apk_names'] is None:
        parser.error('Execution requires an exact APK/APEX inventory')
    if args.output.exists():
        parser.error('Refusing to overwrite an existing signed archive')
    for role in result['required_roles']:
        for suffix in ['.pem', '.pk8', '.x509.pem']:
            if not (args.keys / (role + suffix)).is_file():
                parser.error('Missing private release key role: ' + role)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    environment = dict(os.environ)
    environment['PATH'] = str(args.signer.resolve().parent) + os.pathsep + environment.get('PATH', '')
    subprocess.run([str(args.signer.resolve()), *result['arguments'], str(args.target_files.resolve()), str(args.output.resolve())],
                   check=True, stdin=subprocess.DEVNULL, env=environment, cwd=args.source_root.resolve())
    print('Signed target-files created. Image and certificate audits are still required.')


if __name__ == '__main__':
    main()
