// SPDX-License-Identifier: GPL-3.0-or-later
#include <android/hardware_buffer.h>
#include <android/log.h>
#include <android/native_window_jni.h>
#include <android/surface_control.h>
#include <jni.h>
#include <stdint.h>

namespace {
constexpr char kTag[] = "R8sOpticalMask";
constexpr uint64_t kUsageSamsungOptical = UINT64_C(1) << 34;
constexpr int kPanelWidth = 1080;
constexpr int kPanelHeight = 2400;
constexpr int kCenterX = 540;
constexpr int kCenterY = 2144;
constexpr int kRadius = 100;
constexpr int kMarkerSize = 32;
constexpr uint32_t kCompensation = UINT32_C(0xbf000000);  // ColorOS 75% black.

ASurfaceControl *light;
ASurfaceControl *marker;
AHardwareBuffer *lightBuffer;
AHardwareBuffer *markerBuffer;

AHardwareBuffer *createBuffer(bool markerOnly) {
    AHardwareBuffer_Desc desc = {
        .width = static_cast<uint32_t>(markerOnly ? kMarkerSize : kPanelWidth),
        .height = static_cast<uint32_t>(markerOnly ? kMarkerSize : kPanelHeight),
        .layers = 1,
        .format = AHARDWAREBUFFER_FORMAT_R8G8B8A8_UNORM,
        .usage = AHARDWAREBUFFER_USAGE_CPU_WRITE_OFTEN | AHARDWAREBUFFER_USAGE_GPU_SAMPLED_IMAGE |
                 AHARDWAREBUFFER_USAGE_COMPOSER_OVERLAY | (markerOnly ? kUsageSamsungOptical : 0),
    };
    AHardwareBuffer *buffer = nullptr;
    int error = AHardwareBuffer_allocate(&desc, &buffer);
    if (error) {
        __android_log_print(ANDROID_LOG_ERROR, kTag, "Optical buffer allocation failed: %d", error);
        return nullptr;
    }

    void *pixels = nullptr;
    error = AHardwareBuffer_lock(buffer, AHARDWAREBUFFER_USAGE_CPU_WRITE_OFTEN, -1, nullptr, &pixels);
    if (!error) {
        AHardwareBuffer_describe(buffer, &desc);
        auto *row = static_cast<uint32_t *>(pixels);
        for (uint32_t y = 0; y < desc.height; ++y) {
            for (uint32_t x = 0; x < desc.width; ++x) {
                const int dx = static_cast<int>(x) - kCenterX;
                const int dy = static_cast<int>(y) - kCenterY;
                row[x] = !markerOnly && dx * dx + dy * dy < kRadius * kRadius
                        ? UINT32_MAX : kCompensation;
            }
            row += desc.stride;
        }
        error = AHardwareBuffer_unlock(buffer, nullptr);
    }
    if (error) {
        __android_log_print(ANDROID_LOG_ERROR, kTag, "Optical buffer fill failed: %d", error);
        AHardwareBuffer_release(buffer);
        return nullptr;
    }
    return buffer;
}

void removeLayers() {
    if (!light && !marker)
        return;
    auto *tx = ASurfaceTransaction_create();
    ASurfaceControl *layers[] = {light, marker};
    for (auto *layer : layers) {
        if (!layer)
            continue;
        ASurfaceTransaction_setVisibility(tx, layer, ASURFACE_TRANSACTION_VISIBILITY_HIDE);
        ASurfaceTransaction_reparent(tx, layer, nullptr);
        ASurfaceControl_release(layer);
    }
    ASurfaceTransaction_apply(tx);
    ASurfaceTransaction_delete(tx);
    light = nullptr;
    marker = nullptr;
}
}  // namespace

extern "C" JNIEXPORT void JNICALL
Java_com_android_systemui_biometrics_R8sOpticalMask_hideNative(JNIEnv *, jclass) {
    removeLayers();
}

extern "C" JNIEXPORT void JNICALL
Java_com_android_systemui_biometrics_R8sOpticalMask_showNative(
        JNIEnv *env, jclass, jobject parent, jint left, jint top, jint width, jint height) {
    if (light || !parent || left != kCenterX - kRadius || top != kCenterY - kRadius ||
            width != 2 * kRadius || height != 2 * kRadius) {
        return;
    }
    ANativeWindow *window = ANativeWindow_fromSurface(env, parent);
    if (!window)
        return;

    if (!lightBuffer)
        lightBuffer = createBuffer(false);
    if (!markerBuffer)
        markerBuffer = createBuffer(true);
    if (lightBuffer && markerBuffer) {
        light = ASurfaceControl_createFromWindow(window, "r8s optical fingerprint illumination");
        marker = ASurfaceControl_createFromWindow(window, "r8s optical backlight marker");
    }
    ANativeWindow_release(window);
    if (!light || !marker) {
        removeLayers();
        return;
    }

    // The Samsung marker drives the backlight and is separate from the
    // displayed white spot. Commit the spot and the compensation together.
    auto *tx = ASurfaceTransaction_create();
    ASurfaceTransaction_setZOrder(tx, light, INT32_MAX - 1);
    ASurfaceTransaction_setBuffer(tx, light, lightBuffer, -1);
    ASurfaceTransaction_setVisibility(tx, light, ASURFACE_TRANSACTION_VISIBILITY_SHOW);
    ASurfaceTransaction_setZOrder(tx, marker, INT32_MAX);
    ASurfaceTransaction_setPosition(tx, marker, 0, kCenterY);
    ASurfaceTransaction_setBuffer(tx, marker, markerBuffer, -1);
    ASurfaceTransaction_setVisibility(tx, marker, ASURFACE_TRANSACTION_VISIBILITY_SHOW);
    ASurfaceTransaction_apply(tx);
    ASurfaceTransaction_delete(tx);
}
