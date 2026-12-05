#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Give the Mi-Thorium 64-bit IMS JNI libraries (libimsmedia_jni,
libimscamera_jni) s22a64_ module names, keeping the file names with `stem`.

device/cat/s22/ims (the 32-bit ROM, parsed for every product) defines 32-bit
modules of the same names from the stock V30 files, so the Mi-Thorium ones
were dropped and the arm64 IMS app crashed: its priv-app/ims/lib/arm64
symlinks pointed at /system_ext/lib64/libims*_jni.so, which was not there.

Usage: s22a64_ims_jni.py <Android.bp> <Android.bp.orig> <vendor.mk>.
Re-runnable: renames in place, or puts the block back from the original
Android.bp if an earlier run of s22a64_drop_prebuilts.py removed it."""
import re
import sys

bp, orig, mk = sys.argv[1:4]
NAMES = ("libimsmedia_jni", "libimscamera_jni")
BLOCK = r'^[a-z_0-9]+ \{\n(?:.*\n)*?^\}\n'


def block(text, name):
    for m in re.finditer(BLOCK, text, re.M):
        if re.search(r'^\s+name: "%s",$' % re.escape(name), m.group(0), re.M):
            return m
    return None


def renamed(b, name):
    return b.replace('\tname: "%s",\n' % name,
                     '\tname: "s22a64_%s",\n\tstem: "%s",\n' % (name, name), 1)


text = open(bp).read()
otext = open(orig).read()
for n in NAMES:
    if block(text, "s22a64_" + n):
        print("already", n)
        continue
    m = block(text, n)
    if m:
        text = text[:m.start()] + renamed(m.group(0), n) + text[m.end():]
        print("renamed", n)
    else:
        m = block(otext, n)
        if not m:
            sys.exit("no module %s in %s" % (n, orig))
        text += "\n" + renamed(m.group(0), n)
        print("restored", n)
    assert 'stem: "%s"' % n in text
open(bp, "w").write(text)

s = open(mk).read()
for n in NAMES:
    old, new = "    %s \\\n" % n, "    s22a64_%s \\\n" % n
    if old in s:
        s = s.replace(old, new, 1)
        print("vendor.mk:", n)
open(mk, "w").write(s)
