#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Who requests configstore@1.1-service and the modules no makefile lists.
cd ~/aosp16 || exit 1
D="device hardware/qcom-caf hardware/mithorium vendor/qcom vendor/xiaomi vendor/cat build/make/target"
echo "== configstore@1.1-service in product makefiles"
grep -rn --include='*.mk' 'configstore@1.1-service' $D 2>/dev/null | head
for n in product_manifest.xml rild com.android.ranging libimscamera_jni libimsmedia_jni; do
  echo "== $n"
  grep -rnw --include='*.mk' --include='*.bp' "$n" $D packages/apps/Phone* frameworks/opt/telephony packages/services/Telephony 2>/dev/null | grep -v "name:" | head -4
done
