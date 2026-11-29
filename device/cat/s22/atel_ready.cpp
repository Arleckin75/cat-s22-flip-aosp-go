/*
 * Copyright (C) 2026 The CAT S22 Flip AOSP Go project
 * SPDX-License-Identifier: Apache-2.0
 *
 * Tells the Qualcomm RIL that the telephony UI is up ("ATEL UI ready").
 *
 * The stock firmware sends this from a Qualcomm system app that this ROM does
 * not ship. Without it qcril keeps its screen-off power saving for SMS: it
 * holds incoming SMS while the screen is off and drops them unacknowledged.
 *
 * The message is an OEM hook raw request on
 * vendor.qti.hardware.radio.qcrilhook@1.0::IQtiOemHook (method 2,
 * oemHookRawRequest(serial, vec<int8_t>)), built by hand as a HIDL parcel so no
 * Qualcomm interface library is needed. Payload: "QOEMHOOK", request id
 * 0x8001a (set ATEL UI status), length 1, value 1; integers in host order.
 *
 * Usage: cat_s22_atel_ready [instance]   (default oemhook0)
 */
#define LOG_TAG "cat_s22_atel_ready"

#include <string.h>
#include <unistd.h>

#include <android/hidl/manager/1.0/IServiceManager.h>
#include <hidl/HidlBinderSupport.h>
#include <hidl/ServiceManagement.h>
#include <log/log.h>

namespace {

using ::android::sp;
using ::android::hardware::defaultServiceManager;
using ::android::hardware::hidl_vec;
using ::android::hardware::IBinder;
using ::android::hardware::Parcel;
using ::android::hardware::toBinder;
using ::android::hardware::writeEmbeddedToParcel;
using ::android::hidl::base::V1_0::IBase;

constexpr char kInterface[] = "vendor.qti.hardware.radio.qcrilhook@1.0::IQtiOemHook";
constexpr uint32_t kRawRequest = 2;
constexpr int32_t kSetAtelUiStatus = 0x8001a;

hidl_vec<int8_t> AtelReadyPayload() {
    const int32_t id = kSetAtelUiStatus;
    const int32_t length = 1;
    hidl_vec<int8_t> payload(8 + sizeof(id) + sizeof(length) + 1);
    int8_t* p = payload.data();
    memcpy(p, "QOEMHOOK", 8);
    memcpy(p + 8, &id, sizeof(id));
    memcpy(p + 12, &length, sizeof(length));
    p[16] = 1;
    return payload;
}

// Returns true once the request was handed to the hook.
bool SendOnce(const char* instance) {
    auto service = defaultServiceManager()->get(kInterface, instance);
    if (!service.isOk()) return false;
    sp<IBase> hook = service;
    if (hook == nullptr) return false;

    const hidl_vec<int8_t> payload = AtelReadyPayload();
    Parcel data, reply;
    size_t parent = 0, child = 0;
    data.writeInterfaceToken(kInterface);
    data.writeInt32(1);  // serial
    data.writeBuffer(&payload, sizeof(payload), &parent);
    writeEmbeddedToParcel(payload, &data, parent, 0, &child);
    const auto status =
            toBinder<IBase>(hook)->transact(kRawRequest, data, &reply, IBinder::FLAG_ONEWAY);
    if (status != android::OK) ALOGW("%s: transact error %d", instance, status);
    return status == android::OK;
}

}  // namespace

int main(int argc, char** argv) {
    const char* instance = argc > 1 ? argv[1] : "oemhook0";
    // qcril registers its hook some seconds after it (re)starts. Keep trying
    // for about a minute; once it answers, repeat after a pause because a
    // request that arrives right at registration can be lost (oneway, no ack).
    // Setting the flag twice is harmless.
    const unsigned waits[] = {0, 1, 2, 4, 8, 15, 30};
    for (unsigned wait : waits) {
        sleep(wait);
        if (SendOnce(instance)) {
            sleep(5);
            SendOnce(instance);
            ALOGI("%s: ATEL UI ready sent", instance);
            return 0;
        }
    }
    ALOGW("%s: OEM hook not available", instance);
    return 1;
}
