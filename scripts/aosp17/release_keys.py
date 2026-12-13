#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Create or audit private release keys. Never overwrites keys or downloads tools."""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

DEFAULT_ROLES = ['releasekey', 'platform', 'shared', 'media', 'networkstack', 'sdk_sandbox', 'bluetooth', 'nfc']


def run(command, data=None):
    result = subprocess.run(list(map(str, command)), input=data, capture_output=True)
    if result.returncode:
        # OpenSSL diagnostics do not contain the input key; never print stdout.
        raise RuntimeError(result.stderr.decode(errors='replace'))
    return result.stdout


def private_directory(path):
    path.mkdir(parents=True, exist_ok=True)
    if os.name == 'nt':
        identity = run(['whoami', '/user', '/fo', 'csv', '/nh']).decode(errors='replace')
        sid = list(csv.reader(identity.splitlines()))[-1][-1]
        if not re.fullmatch(r'S-1-[0-9-]+', sid):
            raise RuntimeError('Could not determine owner SID')
        run(['icacls', path, '/inheritance:r', '/grant:r', '*' + sid + ':(OI)(CI)F'])
    else:
        path.chmod(0o700)


def audit(openssl, prefix):
    private = run([openssl, 'pkey', '-in', str(prefix) + '.pem', '-pubout', '-outform', 'DER'])
    pk8 = run([openssl, 'pkey', '-inform', 'DER', '-in', str(prefix) + '.pk8', '-pubout', '-outform', 'DER'])
    public = run([openssl, 'x509', '-in', str(prefix) + '.x509.pem', '-pubkey', '-noout'])
    certificate_key = run([openssl, 'pkey', '-pubin', '-outform', 'DER'], public)
    if private != pk8 or private != certificate_key:
        raise RuntimeError('Certificate/private key mismatch: ' + prefix.name)
    description = run([openssl, 'pkey', '-pubin', '-text', '-noout'], public)
    if b'(4096 bit)' not in description:
        raise RuntimeError('Expected RSA-4096: ' + prefix.name)
    run([openssl, 'x509', '-in', str(prefix) + '.x509.pem', '-checkend', '86400', '-noout'])
    der = run([openssl, 'x509', '-in', str(prefix) + '.x509.pem', '-outform', 'DER'])
    return {'certificate_sha256': hashlib.sha256(der).hexdigest(),
            'public_key_sha256': hashlib.sha256(private).hexdigest(), 'rsa_bits': 4096}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--openssl', default=shutil.which('openssl') or 'C:/Program Files/Git/usr/bin/openssl.exe')
    parser.add_argument('--create', action='store_true', help='Explicitly create missing roles; existing files are audited only')
    parser.add_argument('--role', action='append', dest='roles', help='Additional role/APEX name; may be repeated')
    args = parser.parse_args()
    destination = args.out.resolve()
    repo = Path(__file__).resolve().parents[2]
    if destination.is_relative_to(repo):
        parser.error('Private keys must be outside the repository')
    roles = list(dict.fromkeys(DEFAULT_ROLES + (args.roles or [])))
    if any(not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]{0,95}', r) for r in roles):
        parser.error('Invalid key role')
    marker = destination / 'public-manifest.json'
    if args.create:
        # Never change ACLs on an arbitrary pre-existing directory.
        if destination.exists() and any(destination.iterdir()) and not marker.exists():
            parser.error('Nonempty directory without our key manifest; refusing to alter it')
        os.umask(0o077)
        private_directory(destination)
    elif not marker.is_file():
        parser.error('No existing release-key manifest to audit')
    manifest = json.loads(marker.read_text()) if marker.exists() else {'format': 1, 'keys': {}}
    roles = list(dict.fromkeys(roles + list(manifest['keys'])))
    if any(not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]{0,95}', r) for r in roles):
        raise RuntimeError('Invalid role in existing key manifest')
    for role in roles:
        prefix = destination / role
        files = [Path(str(prefix) + suffix) for suffix in ['.pem', '.pk8', '.x509.pem']]
        if not all(p.is_file() for p in files):
            if any(p.exists() for p in files):
                raise RuntimeError('Incomplete existing key; refusing replacement: ' + role)
            if not args.create:
                raise RuntimeError('Missing role: ' + role)
            run([args.openssl, 'genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:4096', '-out', files[0]])
            run([args.openssl, 'pkcs8', '-topk8', '-nocrypt', '-in', files[0], '-outform', 'DER', '-out', files[1]])
            common_name = 'CAT S22 Flip Release ' + role
            if len(common_name) > 64:
                common_name = common_name[:51] + '.' + hashlib.sha256(role.encode()).hexdigest()[:12]
            run([args.openssl, 'req', '-new', '-x509', '-sha256', '-days', '10000', '-key', files[0],
                 '-out', files[2], '-subj', '/CN=' + common_name + '/'])
        record = audit(args.openssl, prefix)
        old = manifest['keys'].get(role)
        if old is not None and old != record:
            raise RuntimeError('Key differs from existing manifest: ' + role)
        manifest['keys'][role] = record
        if args.create:
            marker.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
        print(role + ' ' + record['certificate_sha256'], flush=True)
    print('Release keys audited; no private key material printed.', flush=True)


if __name__ == '__main__':
    main()
