#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Drop prebuilt modules by name from an Android.bp (blob repos of the
Mi-Thorium vendor) when this tree builds the same name from source.
Usage: s22a64_drop_prebuilts.py <Android.bp> <names file>. Re-runnable."""
import re
import sys

bp, names_file = sys.argv[1], sys.argv[2]
names = {l.strip() for l in open(names_file)
         if l.strip() and not l.startswith("#")}
text = open(bp).read()
out, pos, dropped = [], 0, []
for m in re.finditer(r'^[a-z_0-9]+ \{\n(?:.*\n)*?^\}\n', text, re.M):
    n = re.search(r'^\s+name: "([^"]+)"', m.group(0), re.M)
    if n and n.group(1) in names:
        out.append(text[pos:m.start()])
        pos = m.end()
        dropped.append(n.group(1))
out.append(text[pos:])
open(bp, "w").write("".join(out))
for d in dropped:
    print("dropped", d)
