#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Import pinned, private V30 key HALs for the separate hwkeys product.

Validation only unless --apply is given. No downloads, phone access, key
conversion or data migration. Never publish the generated directory.
"""
import argparse
import hashlib
from pathlib import Path
import struct

DEST = 'device/cat/s22a64/keymaster-stock'
FILES = {
    'bin/hw/android.hardware.keymaster@4.0-service-qti': '3a0b48b28ee9b1a8821ac6454c12409ef63ea7e32b200680f074fe3093aa5db9',
    'bin/hw/android.hardware.gatekeeper@1.0-service-qti': '373c59ef39efc67b3170f69fd7d35d03ee850e9c63d812fb705c6e0483f72646',
    'lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so': '5cb01d056f9139677ad2e3537943692445bea8a9e4e13d0ed0e5793881a64581',
    'lib/hw/gatekeeper.msm8937.so': '49b0dfc989093bebf1a6eb7f950db4e0a6b7af1871ed1896a8fc35bb47cd1cef',
    'lib/libqtikeymaster4.so': 'e58138d6406db52d50962895e87a42c86e1de4fe23ff63837773cee8a949b895',
    'lib/libkeymasterdeviceutils.so': '7f8d614e9166060f483667b0e1e2cd19072fe671d1ec45ba5b8ae9e9afec24b4',
    'lib/libkeymasterutils.so': '294320b98fff80825eb4e30f7e4e2eb407b439750b570b0c57c9124a8e4e68da',
    'lib/libqcbor.so': '89a668f1382a2fc87c7e9b283f9d9d7f21d6282bba4f6b5eb1fd36557afb76fc',
    'lib/libQSEEComAPI.so': '7f86faa8a76027e2672ab1d04d64c98a7c9cb0542e8cd17719cd2f398443ac4f',
    'etc/init/android.hardware.keymaster@4.0-service-qti.rc': '3a063731f78c82b3971d954243f78431cb642fc7856ae371b745aebc710e77fd',
    'etc/init/android.hardware.gatekeeper@1.0-service-qti.rc': '7ce6d8a9f91c4493c39087950535164917b66755ed70c94446ab9533bbad1783',
}
MODULES = {
    'keymaster_service': 'bin/hw/android.hardware.keymaster@4.0-service-qti',
    'gatekeeper_service': 'bin/hw/android.hardware.gatekeeper@1.0-service-qti',
    'gatekeeper_impl': 'lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so',
    'gatekeeper_module': 'lib/hw/gatekeeper.msm8937.so',
    'libqtikeymaster4': 'lib/libqtikeymaster4.so',
    'libkeymasterdeviceutils': 'lib/libkeymasterdeviceutils.so',
    'libkeymasterutils': 'lib/libkeymasterutils.so',
    'libqcbor': 'lib/libqcbor.so',
    'libQSEEComAPI': 'lib/libQSEEComAPI.so',
}


def generated_files():
    blueprint = ['// Private V30 inputs; never publish this directory.\n'
                 '// check_elf_files is false for these unchanged V30 binaries (ELF/linkage\n'
                 '// problems would only show at runtime): verify the hwkeys image on the\n'
                 '// phone before relying on it. Unlike VM-BMS, no ELF check guards them.\n']
    for name, source in MODULES.items():
        binary = source.startswith('bin/')
        kind = 'cc_prebuilt_binary' if binary else 'cc_prebuilt_library_shared'
        lines = [kind + ' {', f'    name: "cat_s22_stock_{name}",',
                 f'    stem: "{Path(source).stem}",', f'    srcs: ["{source}"],',
                 '    compile_multilib: "32",', '    vendor: true,',
                 '    check_elf_files: false,', '    strip: { none: true },']
        if '/hw/' in source:
            lines.append('    relative_install_path: "hw",')
        if binary:
            # Path.stem would remove the ".0-service-qti" suffix on binaries.
            lines[2] = f'    stem: "{Path(source).name}",'
            lines.append(f'    init_rc: ["etc/init/{Path(source).name}.rc"],')
        if name == 'keymaster_service':
            lines.append('    vintf_fragments: ["manifest.xml"],')
        blueprint.append('\n'.join(lines + ['}', '']))
    packages = ['cat_s22_stock_' + name for name in MODULES]
    packages += ['android.hardware.keymaster@4.0.vendor:32',
                 'android.hardware.keymaster@4.1.vendor:32',
                 'android.hardware.gatekeeper@1.0.vendor:32']
    makefile = '# Private V30 input selection. Not an upgrade from software-backed data.\n'
    makefile += 'PRODUCT_PACKAGES += ' + ' '.join(packages) + '\n'
    manifest = '''<!-- Own declarations for unchanged private V30 HALs. -->
<manifest version="2.0" type="device">
    <hal format="hidl">
        <name>android.hardware.keymaster</name>
        <transport>hwbinder</transport>
        <fqname>@4.0::IKeymasterDevice/default</fqname>
    </hal>
    <hal format="hidl">
        <name>android.hardware.gatekeeper</name>
        <transport>hwbinder</transport>
        <fqname>@1.0::IGatekeeper/default</fqname>
    </hal>
</manifest>
'''
    return {'Android.bp': '\n'.join(blueprint).encode(),
            'keymaster-stock.mk': makefile.encode(), 'manifest.xml': manifest.encode()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--stock-vendor', type=Path, required=True)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    stock = args.stock_vendor.resolve(strict=True)
    if not (root / 'device/cat/s22a64/aosp_cat_s22a64_hwkeys.mk').is_file():
        raise RuntimeError('Expected the prepared S22 hardware-key product')
    payloads = {}
    for rel, expected in FILES.items():
        data = (stock / rel).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise RuntimeError('Unexpected V30 input: ' + rel)
        if rel.startswith(('lib/', 'bin/')):
            if data[:6] != b'\x7fELF\x01\x01' or struct.unpack_from('<H', data, 18)[0] != 40:
                raise RuntimeError('Expected little-endian ARM32 ELF: ' + rel)
        payloads[rel] = data
    payloads.update(generated_files())
    # Validate all destinations before writing; reject symlinked parents too.
    for rel, data in payloads.items():
        target = root / DEST / rel
        if not target.resolve().is_relative_to(root):
            raise RuntimeError('Destination escapes the source tree: ' + str(target))
        for parent in (target, *target.parents):
            if parent == root:
                break
            if parent.is_symlink():
                raise RuntimeError('Symlink in destination: ' + str(parent))
        if target.exists() and target.read_bytes() != data:
            raise RuntimeError('Existing private input differs: ' + str(target))
    if args.apply:
        for rel, data in payloads.items():
            target = root / DEST / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            if not target.exists():
                with target.open('xb') as output:
                    output.write(data)
                target.chmod(0o755 if rel.startswith('bin/') else 0o644)
    print(('Imported' if args.apply else 'Validated'), len(FILES),
          'pinned V30 files; hardware product only; no phone/data changes')


if __name__ == '__main__':
    main()
