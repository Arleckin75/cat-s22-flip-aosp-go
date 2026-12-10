# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Add explicit Go memory tuning to Soong's invocation environment in ~/aosp17 (same change as
configure_soong_memory.py, which targets ~/pixelos). Idempotent."""
from pathlib import Path

path = Path.home() / 'aosp17/build/soong/ui/build/soong.go'
text = path.read_text()
old = '\tinvocationEnv := make(map[string]string)'
new = old + '''
	// CAT S22 build host: preserve headroom in the 30 GiB LXC.
	if limit, ok := config.Environment().Get("CAT_S22_SOONG_GOMEMLIMIT"); ok {
		invocationEnv["GOMEMLIMIT"] = limit
	}
	if gc, ok := config.Environment().Get("CAT_S22_SOONG_GOGC"); ok {
		invocationEnv["GOGC"] = gc
	}'''
if 'CAT_S22_SOONG_GOMEMLIMIT' in text:
    print('already patched')
else:
    if text.count(old) != 1:
        raise RuntimeError('Unexpected Soong invocation environment code: %d matches' % text.count(old))
    path.write_text(text.replace(old, new, 1))
    print('patched', path)
