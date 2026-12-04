#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Adapt platform lookups made by the Samsung camera."""
import argparse
from pathlib import Path
import re
import shutil


OEM = "Landroid/os/SemSystemProperties;->"
SYSTEM = "Landroid/os/SystemProperties;->"
APP = "com/sec/android/app/camera"
READERS = {"get", "getBoolean", "getInt", "getLong"}
REGION = {"getCountryCode", "getCountryIso"}
VERSION_FIELDS = {"SEM_FIRST_SDK_INT": "firstSdk", "SEM_PLATFORM_INT": "samsungPlatformVersion"}
VERSION_READ = re.compile(r"sget ([vp]\d+), Landroid/os/Build\$VERSION;->(SEM_[A-Z_]+):I")


def replace_method(code, declaration, original_call, body):
    header = f".method {declaration}"
    method = re.compile(
        rf"(^{re.escape(header)}\n)((?:(?!^[.]end method).)*)(^[.]end method$)",
        re.MULTILINE | re.DOTALL,
    )
    match = method.search(code)
    if match is None or original_call not in match[2]:
        raise ValueError(f"expected original lookup in {declaration}")
    return code[:match.start(2)] + body + code[match.end(2):]


def adapt_display(code):
    # Leave the active HyperOS profile alone and let Android size the app window.
    code = replace_method(
        code, "public static enableMdnieCameraMode(Landroid/content/Context;Z)V",
        "Lcom/samsung/android/hardware/display/SemMdnieManager;",
        "    .locals 0\n\n    return-void\n",
    )
    return replace_method(
        code, "public static isFitToActiveDisplay(Landroid/content/Context;)Z",
        "Landroid/hardware/display/DisplayManager;->semIsFitToActiveDisplay()Z",
        "    .locals 1\n\n    const/4 v0, 0x0\n    return v0\n",
    )


def adapt_call_audio(code):
    owner = f"L{APP}/provider/CallStateManager;"
    manager_field = owner + "->mHyosAudioManager:Landroid/media/AudioManager;"
    context_lookup = f"    invoke-direct {{p0}}, {owner}->getAudioContext()Landroid/content/Context;\n"
    code = replace_method(
        code, "private registerCallStateListeners()V", "->registerCallStateListener(",
        f"""    .locals 3

    iget-object v0, p0, {manager_field}
    if-nez v0, :done

{context_lookup}    move-result-object v0
    const-class v1, Landroid/media/AudioManager;
    invoke-virtual {{v0, v1}}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;
    move-result-object v1
    check-cast v1, Landroid/media/AudioManager;
    if-eqz v1, :done
    invoke-virtual {{v0}}, Landroid/content/Context;->getMainExecutor()Ljava/util/concurrent/Executor;
    move-result-object v2
    invoke-virtual {{v1, v2, p0}}, Landroid/media/AudioManager;->addOnModeChangedListener(Ljava/util/concurrent/Executor;Landroid/media/AudioManager$OnModeChangedListener;)V
    iput-object v1, p0, {manager_field}

    :done
    return-void
""",
    )
    code = replace_method(
        code, "private unregisterCallStateListeners()V", "->unregisterAudioModeReceiver()V",
        f"""    .locals 2

    iget-object v0, p0, {manager_field}
    if-eqz v0, :done
    const/4 v1, 0x0
    iput-object v1, p0, {manager_field}
    invoke-virtual {{v0, p0}}, Landroid/media/AudioManager;->removeOnModeChangedListener(Landroid/media/AudioManager$OnModeChangedListener;)V

    :done
    return-void
""",
    )
    code = replace_method(
        code, "public static isCalling(Landroid/content/Context;)Z", "->isOffHook(",
        """    .locals 2

    const-class v0, Landroid/media/AudioManager;
    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;
    move-result-object v0
    check-cast v0, Landroid/media/AudioManager;
    if-eqz v0, :idle
    invoke-virtual {v0}, Landroid/media/AudioManager;->getMode()I
    move-result v0
    const/4 v1, 0x2
    if-eq v0, v1, :in_call
    const/4 v1, 0x3
    if-eq v0, v1, :in_call

    :idle
    const/4 v0, 0x0
    return v0

    :in_call
    const/4 v0, 0x1
    return v0
""",
    )
    code = code.replace(
        ".super Ljava/lang/Object;\n",
        ".super Ljava/lang/Object;\n.implements Landroid/media/AudioManager$OnModeChangedListener;\n",
        1,
    ).replace(
        "# instance fields\n",
        "# instance fields\n.field private mHyosAudioManager:Landroid/media/AudioManager;\n",
        1,
    )
    return code + "\n" + Path(__file__).with_name("HyosCameraCallState.inc").read_text()


def adapt_audio_tags(code):
    return code.replace(
        "Landroid/media/AudioAttributes$Builder;->semAddAudioTag(",
        "Landroid/media/AudioAttributes$Builder;->addTag(",
    )


def adapt_performance_hints(code):
    # HyperOS manages CPU and GPU clocks through its own power HAL.
    return code.replace(
        "Lcom/samsung/android/os/SemDvfsManager;",
        f"L{APP}/HyosCameraPerformance;",
    )


def adapt_view_calls(code):
    # Keep the app layouts and omit One UI's additional pointer and shape styling.
    code = re.sub(
        r"^[ \t]*invoke-virtual(?:/range)? \{[^}]*\}, Landroid/(?:widget|view)/[^ ;]+;"
        r"->sem(?:SetHoverPopupType[(]I[)]|SetButtonShapeEnabled[(]Z[)]|"
        r"SetRoundedCorners[(]I(?:Landroid/util/Pair;)?[)]|SetRoundedCornerColor[(]II[)])V\n",
        "",
        code,
        flags=re.MULTILINE,
    )
    # Samsung's donor implementation of the SurfaceView reset is already a no-op.
    code = re.sub(
        r"^[ \t]*invoke-virtual \{[^}]*\}, Landroid/view/SurfaceView;"
        r"->semResetRenderNodePosition[(][)]V\n",
        "",
        code,
        flags=re.MULTILINE,
    )
    return code.replace("->semRequestAccessibilityFocus()Z", "->requestAccessibilityFocus()Z").replace(
        "->semClearAccessibilityFocus()V", "->clearAccessibilityFocus()V"
    ).replace(
        "Landroid/view/ViewGroup$MarginLayoutParams;->semSetMarginsRelative(IIII)V",
        "Landroid/view/ViewGroup$MarginLayoutParams;->setMarginsRelative(IIII)V",
    ).replace(
        "Landroid/view/Display;->semGetType()I",
        "Landroid/view/Display;->getType()I",
    )


def adapt_system_keys(code):
    # The OEM hook reserves Home and Recents. Leave them to Android.
    return replace_method(
        code, "private synthetic lambda$requestSystemKeyEvents$2(ZILjava/lang/Integer;)V",
        "Lcom/samsung/android/view/SemWindowManager;",
        "    .locals 0\n\n    return-void\n",
    )


def adapt_camera_outputs(code):
    return code.replace(
        "Landroid/hardware/camera2/params/OutputConfiguration;->semCreateOutputConfiguration(",
        f"L{APP}/HyosCameraOutput;->create(",
    )


def adapt_preview_size(code):
    # The Samsung JNI wrapper loads libcore2nativeutil from its system namespace.
    # Camera2 already queries the producer's dimensions on HyperOS.
    return replace_method(
        code, "public static getSurfaceSize(Landroid/view/Surface;)Landroid/util/Size;",
        "->nativeDetectSurfaceDimens(Landroid/view/Surface;[I)I",
        """    .locals 1

    invoke-static {p0}, Landroid/hardware/camera2/utils/SurfaceUtils;->getSurfaceSize(Landroid/view/Surface;)Landroid/util/Size;
    move-result-object v0
    return-object v0
""",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apktool_tree", type=Path)
    root = parser.parse_args().apktool_tree
    app, = root.glob(f"smali*/{APP}/CameraApplication.smali")
    pattern = re.compile(re.escape(OEM) + r"(\w+)\(")
    updates = {}
    user_id = "Landroid/os/UserHandle;->semGetMyUserId()I"
    android_user_id = "Landroid/os/UserHandle;->myUserId()I"
    found_fields = set()

    def replace_version(match):
        register, field = match.groups()
        if field not in VERSION_FIELDS:
            raise ValueError(f"unexpected Samsung version field {field}")
        found_fields.add(field)
        return (
            f"invoke-static {{}}, L{APP}/HyosCameraRegion;->{VERSION_FIELDS[field]}()I"
            f"\n\n    move-result {register}"
        )

    # Samsung's carrier-video query uses ISemTelephony, absent on HyperOS.
    # Keep the app's separate platform audio-mode check and camera arbitration.
    call_state, = root.glob(f"smali*/{APP}/provider/CallStateManager.smali")
    video_call = re.compile(
        r"(^[.]method public static isVTCallOngoing[(]Landroid/content/Context;[)]Z\n)"
        r"(?:(?!^[.]end method).)*?Landroid/telephony/TelephonyManager;->semIsVideoCall[(][)]Z"
        r"(?:(?!^[.]end method).)*?(^[.]end method$)",
        re.MULTILINE | re.DOTALL,
    )
    call_adapter, count = video_call.subn(
        r"\g<1>    .locals 1\n\n    const/4 v0, 0x0\n    return v0\n\g<2>",
        call_state.read_text(),
    )
    if count != 1:
        raise ValueError("expected Samsung carrier-video lookup in CallStateManager")
    updates[call_state] = adapt_call_audio(call_adapter).replace(
        "Landroid/telephony/TelephonyManager;->semGetCallState(I)I",
        "Landroid/telephony/TelephonyManager;->getCallState(I)I",
    )

    display_util, = root.glob(f"smali*/{APP}/util/Util.smali")
    updates[display_util] = adapt_display(display_util.read_text())
    window_manager, = root.glob(f"smali*/{APP}/CameraWindowManager.smali")
    updates[window_manager] = adapt_system_keys(window_manager.read_text())
    surface_utils, = root.glob("smali*/com/samsung/android/camera/core2/util/NativeUtils.smali")
    updates[surface_utils] = adapt_preview_size(surface_utils.read_text())


    for file in root.glob("smali*/**/*.smali"):
        code = updates[file] if file in updates else file.read_text()
        methods = set(pattern.findall(code))
        adapted = adapt_audio_tags(VERSION_READ.sub(replace_version, code)).replace(user_id, android_user_id)
        adapted = adapt_camera_outputs(adapt_view_calls(adapt_performance_hints(adapted)))
        # Post-processing selects its storage paths for the user running this APK.
        adapted = adapted.replace(
            "Landroid/app/ActivityManager;->semGetCurrentUser()I", android_user_id
        )
        adapted = adapted.replace(
            "->semGetWifiDisplayStatus()Landroid/hardware/display/SemWifiDisplayStatus;",
            "->getWifiDisplayStatus()Landroid/hardware/display/WifiDisplayStatus;",
        ).replace(
            "Landroid/hardware/display/SemWifiDisplayStatus;->getActiveDisplayState()I",
            "Landroid/hardware/display/WifiDisplayStatus;->getActiveDisplayState()I",
        )
        if not methods and adapted == code:
            continue
        code = adapted
        if unexpected := methods - READERS - REGION:
            raise ValueError(f"{file}: unexpected Samsung property methods {sorted(unexpected)}")
        for name in methods & REGION:
            code = code.replace(OEM + name + "(", f"L{APP}/HyosCameraRegion;->{name}(")
        updates[file] = code.replace(OEM, SYSTEM)
    if found_fields != VERSION_FIELDS.keys():
        raise ValueError("expected both Samsung version fields in the donor")
    loader = root / "smali_classes3/O1/f.smali"
    code = updates[loader]
    property_read = re.compile(
        r'(const-string v0, "ro[.]build[.]version[.]oneui"\s+(?:[.]line \d+\s+)*)(const/4 v1, 0x0)'
    )
    # The donor rejects zero. Use the r8s stock One UI 5.1 value only for the camera's enum.
    code, count = property_read.subn(r"\g<1>const v1, 0xc3b4", code)
    if count != 1:
        raise ValueError("expected one One UI version default in the Samsung camera")
    updates[loader] = code
    for file, code in updates.items():
        file.write_text(code)
    for name in ("HyosCameraRegion.smali", "HyosCameraPerformance.smali", "HyosCameraOutput.smali"):
        shutil.copy2(Path(__file__).with_name(name), app.parent)


if __name__ == "__main__":
    main()
