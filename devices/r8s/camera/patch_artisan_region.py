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
    updates[call_state] = call_adapter.replace(
        "Landroid/telephony/TelephonyManager;->semGetCallState(I)I",
        "Landroid/telephony/TelephonyManager;->getCallState(I)I",
    )

    for file in root.glob("smali*/**/*.smali"):
        code = updates[file] if file in updates else file.read_text()
        methods = set(pattern.findall(code))
        adapted = VERSION_READ.sub(replace_version, code).replace(user_id, android_user_id)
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
    shutil.copy2(Path(__file__).with_name("HyosCameraRegion.smali"), app.parent)


if __name__ == "__main__":
    main()
