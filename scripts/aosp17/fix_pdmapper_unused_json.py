#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Drop one unused DT_NEEDED from the pinned S22 arm64 vendor prebuilt.

No proprietary bytes are distributed here. Default: validate and report only.
Apply before building, with a private backup outside the Android source tree.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile

ORIGINAL_SHA256 = '881d8ab943a656932e2ad0732724f0d26ebc122ab632cd38a65858dae1e6b762'
PATCHED_SHA256 = '44bf39812bcb10c34be20a781eb8e91516f589786c29661df1cb6eca441c3373'
RELATIVE_PATH = 'vendor/xiaomi/mithorium-common-4.19/proprietary/vendor/lib64/libpdmapper.so'
EXPECTED_IMPORTS = {
    '__cxa_finalize', '__android_log_print', '__stack_chk_fail', 'property_get',
    'common_qmi_idl_type_table_object_v01',
}


def require(condition, message):
    """Explicit validation: unlike assert, it still runs under python -O."""
    if not condition:
        raise ValueError(message if isinstance(message, str) else repr(message))


def sha(data):
    return hashlib.sha256(data).hexdigest()


def dynamic(data):
    require(data[:7] == b'\x7fELF\x02\x01\x01', 'Expected little-endian ELF64')
    header = struct.unpack_from('<16sHHIQQQIHHHHHH', data)
    require(header[1:4] == (3, 183, 1), 'Expected AArch64 ET_DYN')
    require(header[9] == 56 and 0 < header[10] < 128, 'Check failed: header[9] == 56 and 0 < header[10] < 128')
    segments = [struct.unpack_from('<IIQQQQQQ', data, header[5] + index * 56)
                for index in range(header[10])]
    tables = [segment for segment in segments if segment[0] == 2]
    require(len(tables) == 1, 'Check failed: len(tables) == 1')
    offset, size = tables[0][2], tables[0][5]
    require(size % 16 == 0 and offset + size <= len(data), 'Check failed: size % 16 == 0 and offset + size <= len(data)')
    entries = []
    for pos in range(offset, offset + size, 16):
        entry = struct.unpack_from('<QQ', data, pos)
        entries.append(entry)
        if entry[0] == 0:
            break
    require(entries[-1][0] == 0, 'Unterminated dynamic table')
    values = dict(entries)
    address, string_size = values[5], values[10]
    loads = [segment for segment in segments if segment[0] == 1
             and segment[3] <= address
             and address + string_size <= segment[3] + segment[5]]
    require(len(loads) == 1, 'Check failed: len(loads) == 1')
    string_offset = loads[0][2] + address - loads[0][3]
    strings = data[string_offset:string_offset + string_size]
    needed = []
    for index, (tag, value) in enumerate(entries):
        if tag == 1:
            require(value < len(strings), 'Check failed: value < len(strings)')
            end = strings.index(b'\0', value)
            needed.append((index, strings[value:end].decode('ascii')))
    return offset, size, entries, needed


def symbols(path):
    text = subprocess.check_output(['readelf', '--dyn-syms', '--wide', str(path)], text=True)
    rows = [line.strip() for line in text.splitlines() if re.match(r'^\s*\d+:', line)]
    require(rows, 'No independently readable dynamic symbols')
    imports = {match.group(1).split('@')[0] for line in rows
               if (match := re.search(r'\bUND\s+(\S+)', line))}
    require(imports == EXPECTED_IMPORTS, ('Unexpected imports', sorted(imports)))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', required=True, type=Path, help='Prepared A17 source tree')
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--backup', type=Path, help='Private original-file backup; required with --apply')
    args = parser.parse_args()
    root = args.root.resolve()
    target = root / RELATIVE_PATH
    require(target.is_file() and not target.is_symlink(), 'Check failed: target.is_file() and not target.is_symlink()')
    require(target.resolve().is_relative_to(root), 'Check failed: target.resolve().is_relative_to(root)')
    data = target.read_bytes()
    current = sha(data)
    original_symbols = symbols(target)
    offset, size, entries, needed = dynamic(data)
    if PATCHED_SHA256 is not None and current == PATCHED_SHA256:
        require(all(name != 'libjson.so' for index, name in needed), "Check failed: all(name != 'libjson.so' for index, name in needed)")
        print(json.dumps(dict(path=str(target), sha256=current, already_applied=True)))
        return
    require(current == ORIGINAL_SHA256, ('Unknown vendor input', current))
    matches = [index for index, name in needed if name == 'libjson.so']
    require(len(matches) == 1, 'Check failed: len(matches) == 1')
    index = matches[0]
    new_entries = entries[:index] + entries[index + 1:]
    patched = bytearray(data)
    table_end = offset + len(entries) * 16
    patched[offset:table_end] = b''.join(struct.pack('<QQ', *entry) for entry in new_entries) + bytes(16)
    patched = bytes(patched)
    require(len(data) == len(patched), 'Check failed: len(data) == len(patched)')
    require(data[:offset] == patched[:offset] and data[offset + size:] == patched[offset + size:], 'Check failed: data[:offset] == patched[:offset] and data[offset + size:] == patched[offset + size:]')
    require(data[table_end:offset + size] == patched[table_end:offset + size], 'Check failed: data[table_end:offset + size] == patched[table_end:offset + size]')
    new_offset, new_size, actual, new_needed = dynamic(patched)
    require((new_offset, new_size, actual) == (offset, size, new_entries), 'Check failed: (new_offset, new_size, actual) == (offset, size, new_entries)')
    require([name for index, name in new_needed] == [name for index, name in needed if name != 'libjson.so'], "Check failed: [name for index, name in new_needed] == [name for index, name in needed if name != 'libjson.so']")
    with tempfile.TemporaryDirectory(prefix='cat-s22-pdmapper-check-') as scratch:
        candidate = Path(scratch) / 'libpdmapper.so'
        candidate.write_bytes(patched)
        require(symbols(candidate) == original_symbols, 'Dynamic symbols changed')
        subprocess.run(['readelf', '--dynamic', str(candidate)], stdout=subprocess.DEVNULL, check=True)
    digest = sha(patched)
    if PATCHED_SHA256 is not None:
        require(digest == PATCHED_SHA256, 'Check failed: digest == PATCHED_SHA256')
    if args.apply:
        require(PATCHED_SHA256 is not None, 'Record the checked output hash first')
        require(args.backup is not None, '--backup is required')
        backup = args.backup.resolve()
        require(not backup.is_relative_to(root), 'Keep the private backup outside the source tree')
        backup.parent.mkdir(parents=True, exist_ok=True)
        if backup.exists():
            require(backup.read_bytes() == data, 'Existing backup differs')
        else:
            with backup.open('xb') as stream:
                stream.write(data)
        descriptor, name = tempfile.mkstemp(prefix='.libpdmapper-', dir=target.parent)
        try:
            with os.fdopen(descriptor, 'wb') as stream:
                stream.write(patched)
            os.chmod(name, target.stat().st_mode & 0o777)
            os.replace(name, target)
        finally:
            Path(name).unlink(missing_ok=True)
    print(json.dumps(dict(path=str(target), original_sha256=current, patched_sha256=digest,
                          removed_needed='libjson.so', imports_exports_unchanged=True,
                          outside_dynamic_table_unchanged=True, applied=args.apply), indent=2))


if __name__ == '__main__':
    main()
