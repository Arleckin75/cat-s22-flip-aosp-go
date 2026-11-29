// Copyright (C) 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0

#include <android-base/logging.h>
#include <android/binder_manager.h>
#include <binder/ProcessState.h>
#include <dlfcn.h>
#include <hidl/HidlTransportSupport.h>
#include <hwbinder/ProcessState.h>
#include <signal.h>

#include <string>

#include "BluetoothAudioProviderFactory.h"

using aidl::android::hardware::bluetooth::audio::BluetoothAudioProviderFactory;

// Both factories must live in this process: the audio module and the Bluetooth
// provider exchange PCM data through one instance of the session library.
int main() {
    signal(SIGPIPE, SIG_IGN);
    android::hardware::configureRpcThreadpool(16, true);
    android::ProcessState::initWithDriver("/dev/binder");
    android::ProcessState::self()->startThreadPool();
    android::hardware::ProcessState::self()->startThreadPool();

    auto provider = ndk::SharedRefBase::make<BluetoothAudioProviderFactory>();
    const std::string providerName =
            std::string(BluetoothAudioProviderFactory::descriptor) + "/sysbta";
    CHECK_EQ(STATUS_OK, AServiceManager_addService(provider->asBinder().get(),
                                                  providerName.c_str()));

#if defined(__LP64__)
    constexpr const char* directory = "/system/lib64/hw/";
#else
    constexpr const char* directory = "/system/lib/hw/";
#endif
    for (const char* version : {"2.0", "4.0", "5.0", "6.0", "7.0", "7.1"}) {
        const std::string library = std::string(directory) + "android.hardware.audio@" +
                                    version + "-impl-cat-s22.so";
        // Keep the handle open for the lifetime of the registered service.
        void* handle = dlopen(library.c_str(), RTLD_NOW | RTLD_LOCAL);
        CHECK(handle != nullptr) << library << ": " << dlerror();
        dlerror();
        auto registerFactory = reinterpret_cast<android::status_t (*)(const char*)>(
                dlsym(handle, "catS22RegisterAudioFactory"));
        CHECK(registerFactory != nullptr) << library << ": " << dlerror();
        CHECK_EQ(android::OK, registerFactory("sysbta")) << library;
    }

    LOG(INFO) << "CAT S22 Bluetooth provider and audio factories registered as sysbta";
    android::hardware::joinRpcThreadpool();
    return 1;
}
