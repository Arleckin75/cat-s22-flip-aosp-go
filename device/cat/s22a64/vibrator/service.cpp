// Copyright (C) 2026 The CAT S22 Flip AOSP Go project
// SPDX-License-Identifier: Apache-2.0

#define LOG_TAG "CatS22Vibrator"
#include <aidl/android/hardware/vibrator/BnVibrator.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <hardware/hardware.h>
#include <hardware/vibrator.h>
#include <log/log.h>

#include <cerrno>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

namespace vib = aidl::android::hardware::vibrator;
using ndk::ScopedAStatus;

// The AOSP legacy module drives this phone's qpnp LED vibrator via
// state/duration/activate. Expose only its actual on/off functionality.
class Vibrator final : public vib::BnVibrator {
  public:
    explicit Vibrator(vibrator_device_t* device) : device_(device) {}
    ~Vibrator() override { device_->common.close(&device_->common); }

    ScopedAStatus getCapabilities(int32_t* result) override {
        *result = 0;
        return ScopedAStatus::ok();
    }
    ScopedAStatus off() override {
        std::lock_guard lock(mutex_);
        return status(device_->vibrator_off(device_));
    }
    ScopedAStatus on(int32_t timeoutMs,
                    const std::shared_ptr<vib::IVibratorCallback>& callback) override {
        if (timeoutMs <= 0) return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        if (callback) return unsupported();  // No CAP_ON_CALLBACK.
        std::lock_guard lock(mutex_);
        return status(device_->vibrator_on(device_, static_cast<unsigned int>(timeoutMs)));
    }
    ScopedAStatus perform(vib::Effect, vib::EffectStrength,
                         const std::shared_ptr<vib::IVibratorCallback>&,
                         int32_t* durationMs) override {
        *durationMs = 0;
        return unsupported();  // Framework uses its software effect fallbacks.
    }
    ScopedAStatus getSupportedEffects(std::vector<vib::Effect>* result) override {
        result->clear();
        return ScopedAStatus::ok();
    }
    ScopedAStatus setAmplitude(float) override { return unsupported(); }
    ScopedAStatus setExternalControl(bool) override { return unsupported(); }
    ScopedAStatus getCompositionDelayMax(int32_t*) override { return unsupported(); }
    ScopedAStatus getCompositionSizeMax(int32_t*) override { return unsupported(); }
    ScopedAStatus getSupportedPrimitives(std::vector<vib::CompositePrimitive>* result) override {
        result->clear();
        return ScopedAStatus::ok();
    }
    ScopedAStatus getPrimitiveDuration(vib::CompositePrimitive, int32_t*) override {
        return unsupported();
    }
    ScopedAStatus compose(const std::vector<vib::CompositeEffect>&,
                         const std::shared_ptr<vib::IVibratorCallback>&) override {
        return unsupported();
    }
    ScopedAStatus getSupportedAlwaysOnEffects(std::vector<vib::Effect>* result) override {
        result->clear();
        return ScopedAStatus::ok();
    }
    ScopedAStatus alwaysOnEnable(int32_t, vib::Effect, vib::EffectStrength) override {
        return unsupported();
    }
    ScopedAStatus alwaysOnDisable(int32_t) override { return unsupported(); }

  private:
    static ScopedAStatus unsupported() {
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }
    static ScopedAStatus status(int result) {
        if (result == 0) return ScopedAStatus::ok();
        ALOGE("Legacy vibrator operation failed: %d", result);
        return ScopedAStatus::fromServiceSpecificError(result < 0 ? -result : EIO);
    }
    vibrator_device_t* device_;
    std::mutex mutex_;
};

int main() {
    const hw_module_t* module = nullptr;
    int result = hw_get_module(VIBRATOR_HARDWARE_MODULE_ID, &module);
    if (result != 0 || !module || !module->methods || !module->methods->open) {
        ALOGE("Cannot load the hardware vibrator module: %d", result);
        return 1;
    }
    hw_device_t* hardware = nullptr;
    result = module->methods->open(module, VIBRATOR_HARDWARE_MODULE_ID, &hardware);
    if (result != 0 || !hardware) {
        ALOGE("Cannot open the hardware vibrator: %d", result);
        return 1;
    }
    auto* device = reinterpret_cast<vibrator_device_t*>(hardware);
    if (!device->vibrator_on || !device->vibrator_off || !device->common.close) {
        ALOGE("Incomplete legacy vibrator interface");
        if (hardware->close) hardware->close(hardware);
        return 1;
    }
    auto service = ndk::SharedRefBase::make<Vibrator>(device);
    ABinderProcess_setThreadPoolMaxThreadCount(1);
    std::string name = std::string(vib::IVibrator::descriptor) + "/default";
    if (AServiceManager_addService(service->asBinder().get(), name.c_str()) != STATUS_OK) {
        ALOGE("Cannot register %s", name.c_str());
        return 1;
    }
    ALOGI("Registered %s using the real legacy vibrator module", name.c_str());
    ABinderProcess_joinThreadPool();
    return 1;
}
