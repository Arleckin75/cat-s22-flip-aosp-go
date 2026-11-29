// Copyright (C) 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0

#include "core/default/DevicesFactory.h"

// Each version is compiled separately with the corresponding AOSP headers.
extern "C" __attribute__((visibility("default")))
android::status_t catS22RegisterAudioFactory(const char* instance) {
    using namespace android::hardware::audio::CPP_VERSION;
    android::sp<IDevicesFactory> factory = new implementation::DevicesFactory();
    return factory->registerAsService(instance);
}
