#!/usr/bin/env python3
"""Assemble the flashable set: super.img (system + vendor), boot.img, vbmeta.

Contents (boot and vendor are the builder's own stock V30, unchanged):
  boot.img    stock V30 boot image, byte for byte
  vendor.img  stock V30 vendor, byte for byte
  vbmeta      fresh unsigned AOSP vbmeta, flags=3 (verification and hashtree
              off); only valid on an unlocked bootloader
  super.img   sparse; same 2.5 GiB size and qti_dynamic_partitions group as V30

The stock fstab still lists the product partition for first-stage mount. The
TrebleDroid system image carries product inside system and ships AOSP's GSI
skip_mount.cfg, so first-stage init skips /product; there is no product
partition in super. The package checks that skip_mount.cfg lists /product.
The sparse super is checked to round-trip to byte-identical partitions.
"""
from pathlib import Path
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys

env = os.environ
root = Path(env['CAT_S22_SOURCE'])
stock = Path(env['CAT_S22_STOCK']) / 'v30'
out = Path(env['CAT_S22_OUT'])
product_out = Path(env['CAT_S22_PRODUCT_OUT'])
host_bin = root / 'out/host/linux-x86/bin'
work, images, reports = out / 'work', out / 'images', out / 'reports'
SUPER_SIZE, GROUP_SIZE = 2684354560, 2680160256


def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(4 * 1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def debugfs(image, command, write=False):
    args = ['debugfs'] + (['-w'] if write else []) + ['-R', command, str(image)]
    return subprocess.run(args, capture_output=True, check=True).stdout


def build_boot():
    shutil.copyfile(stock / 'boot.img', out / 'boot.img')
    if sha(out / 'boot.img') != sha(stock / 'boot.img'):
        raise RuntimeError('boot.img copy mismatch')


def build_vendor():
    shutil.copyfile(stock / 'vendor.img', images / 'vendor.img')
    if sha(images / 'vendor.img') != sha(stock / 'vendor.img'):
        raise RuntimeError('vendor.img copy mismatch')


def check_skip_mount():
    """First-stage init must skip the stock fstab's /product entry."""
    system = images / 'system.img'
    target = debugfs(system, 'stat /system/etc/init/config').decode()
    config = debugfs(system, 'cat /system/system_ext/etc/init/config/skip_mount.cfg').decode()
    if '/system/system_ext/etc/init/config' not in target or '/product' not in config.split():
        raise RuntimeError('system.img lacks the GSI skip_mount.cfg for /product')


def build_vbmeta():
    """A fresh, unsigned AOSP vbmeta with verification and hashtree off (flags=3).

    Built with AOSP's avbtool, so it holds nothing from CAT (no key, props or
    hashes). Only valid on an unlocked bootloader.
    """
    vbmeta = out / 'vbmeta-disabled.img'
    subprocess.run([sys.executable, str(root / 'external/avb/avbtool.py'), 'make_vbmeta_image',
                    '--flags', '3', '--padding_size', '4096', '--output', str(vbmeta)], check=True)
    data = vbmeta.read_bytes()
    if data[:4] != b'AVB0' or struct.unpack_from('>I', data, 120)[0] != 3:
        raise RuntimeError('Unexpected vbmeta header')


def build_super():
    args = [str(host_bin / 'lpmake'), '--metadata-size', '65536', '--super-name', 'super',
            '--metadata-slots', '2', '--device', f'super:{SUPER_SIZE}',
            '--group', f'qti_dynamic_partitions:{GROUP_SIZE}']
    for name in ('system', 'vendor'):
        image = images / (name + '.img')
        args += ['--partition', f'{name}:readonly:{image.stat().st_size}:qti_dynamic_partitions',
                 '--image', f'{name}={image}']
    args += ['--sparse', '--output', str(out / 'super.img')]
    subprocess.run(args, check=True)
    raw = work / 'super.raw.img'
    subprocess.run([str(host_bin / 'simg2img'), str(out / 'super.img'), str(raw)], check=True)
    if raw.stat().st_size != SUPER_SIZE:
        raise RuntimeError('Incorrect expanded super size')
    (reports / 'lpdump.txt').write_bytes(subprocess.check_output([str(host_bin / 'lpdump'), str(raw)]))
    roundtrip = work / 'roundtrip'
    shutil.rmtree(roundtrip, ignore_errors=True)
    roundtrip.mkdir()
    subprocess.run([str(host_bin / 'lpunpack'), str(raw), str(roundtrip)], check=True)
    for name in ('system.img', 'vendor.img'):
        if sha(images / name) != sha(roundtrip / name):
            raise RuntimeError('Sparse super round-trip mismatch: ' + name)
    raw.unlink()


for directory in (work, images, reports):
    directory.mkdir(parents=True, exist_ok=True)
shutil.copyfile(product_out / 'system.img', images / 'system.img')
subprocess.run(['e2fsck', '-fn', str(images / 'system.img')], check=True)
check_skip_mount()
build_boot()
build_vendor()
build_vbmeta()
build_super()
files = [out / 'boot.img', out / 'vbmeta-disabled.img', out / 'super.img',
         images / 'system.img', images / 'vendor.img']
manifest = {str(p.relative_to(out)): {'bytes': p.stat().st_size, 'sha256': sha(p)} for p in files}
manifest['physical_super_bytes'] = SUPER_SIZE
(out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
print('Verified package:', out)
