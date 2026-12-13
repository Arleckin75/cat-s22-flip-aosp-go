#!/usr/bin/env python3
# Copyright 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Build with an existing Android SDK/JDK; never download dependencies."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--out', type=Path, required=True, help='Private artifact directory outside the repository')
parser.add_argument('--sdk', type=Path, default=Path(os.environ.get('ANDROID_SDK_ROOT', str(Path.home() / 'AppData/Local/Android/Sdk'))))
args = parser.parse_args()
source = Path(__file__).resolve().parent
out = args.out.resolve()
repo = source.parents[1]
assert not out.is_relative_to(repo), 'Keep APKs and development signing keys outside the repository'
out.mkdir(parents=True, exist_ok=True)
build = args.sdk / 'build-tools/36.0.0'
android = args.sdk / 'platforms/android-36/android.jar'
assert android.is_file(), android
exe = '.exe' if os.name == 'nt' else ''
java = shutil.which('java' + exe)
javac = shutil.which('javac' + exe)
keytool = shutil.which('keytool' + exe)
assert java and javac and keytool, 'An installed JDK is required'

def run(command):
    subprocess.run(list(map(str, command)), check=True)

classes = out / 'classes'
classes.mkdir(exist_ok=True)
run([javac, '-encoding', 'UTF-8', '-source', '8', '-target', '8', '-bootclasspath', android,
     '-classpath', build / 'core-lambda-stubs.jar', '-d', classes, *source.glob('src/cats22/fieldcheck/*.java')])
run([java, '-cp', build / 'lib/d8.jar', 'com.android.tools.r8.D8', '--release', '--min-api', '30',
     '--lib', android, '--output', out, *classes.rglob('*.class')])
unsigned = out / 'field-check-unsigned.apk'
run([build / ('aapt2' + exe), 'link', '-o', unsigned, '-I', android, '--manifest', source / 'AndroidManifest.xml'])
with zipfile.ZipFile(unsigned, 'a', compression=zipfile.ZIP_DEFLATED) as apk:
    apk.write(out / 'classes.dex', 'classes.dex')
aligned = out / 'field-check-aligned.apk'
run([build / ('zipalign' + exe), '-f', '4', unsigned, aligned])
key = out / 'field-check-debug.p12'
if not key.exists():
    run([keytool, '-genkeypair', '-keystore', key, '-storetype', 'PKCS12', '-storepass', 'android',
         '-alias', 'fieldcheck', '-keypass', 'android', '-keyalg', 'RSA', '-keysize', '2048',
         '-validity', '3650', '-dname', 'CN=CAT S22 Development Field Check'])
signed = out / 'field-check.apk'
signer = [java, '-jar', build / 'lib/apksigner.jar']
run([*signer, 'sign', '--ks', key, '--ks-key-alias', 'fieldcheck', '--ks-pass', 'pass:android',
     '--key-pass', 'pass:android', '--out', signed, aligned])
run([*signer, 'verify', '--verbose', signed])
print(signed)
