#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# For each NOT IN TREE module, show which product makefile requests it.
cd ~/aosp16 || exit 1
for m in $(grep "NOT IN TREE" ~/logs/s22a64/missing-where.txt | cut -d" " -f1 | sed "s/:64//"); do
  f=$(grep -rlw --include='*.mk' "$m" device/xiaomi device/cat/s22a64 hardware/mithorium hardware/qcom-caf vendor/qcom vendor/cat 2>/dev/null | head -2 | tr "\n" " ")
  echo "$m <= ${f:-?}"
done
