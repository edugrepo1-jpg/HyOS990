#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage the app-local libraries used by the standalone Artisan test APK."""
from pathlib import Path
import re
import shutil
import sys
import xml.etree.ElementTree as ET
import zipfile


ANDROID = "{http://schemas.android.com/apk/res/android}"
FRAMEWORK_JARS = ("secimaging", "semextendedformat")
IMAGING_LIBRARIES = (
    "libMyFilterPlugin.camera.samsung.so",
    "libagifencoder.quram.so",
    "libexifa.camera.samsung.so",
    "libjpega.camera.samsung.so",
    "libsecimaging.camera.samsung.so",
    "libsecimaging_pdk.camera.samsung.so",
    "libOpenCv.camera.samsung.so",
    "libSEF.quram.so",
    "libheifcapture.so",
    "libimagecodec.quram.so",
    "libjpegsq.media.samsung.so",
    "libnativecfms.so",
    "libpadm.so",
    "libphotohdr.so",
    "libsavscmn.so",
    "libsccore.so",
    "libsecjpeginterface.camera.samsung.so",
    "libsecultrahdr.so",
    "libsimba.media.samsung.so",
)
CODEC_APEX_LIBRARIES = ("libimagecodec.media.quram.so", "libsimba.heifdec.media.samsung.so")


def stage(work, donor, stock, codec):
    root = work / "camera"
    native = root / "lib/arm64-v8a"
    native.mkdir(parents=True, exist_ok=True)
    for library in IMAGING_LIBRARIES:
        shutil.copy2(donor / "lib64" / library, native)
    for library in CODEC_APEX_LIBRARIES:
        shutil.copy2(codec / library, native)
    shutil.copy2(stock / "lib64/libFoodDetector.camera.samsung.so", native)

    for jar in FRAMEWORK_JARS:
        with zipfile.ZipFile(donor / "framework" / f"{jar}.jar") as source:
            dex = source.read("classes.dex")
        (work / f"{jar}.dex").write_bytes(dex)

    manifest = root / "AndroidManifest.xml"
    ET.register_namespace("android", ANDROID[1:-1])
    tree = ET.parse(manifest)
    app = tree.getroot().find("application")
    if tree.getroot().get("package") != "com.sec.android.app.camera" or app is None:
        raise ValueError("expected the Samsung Camera application manifest")
    app.set(ANDROID + "extractNativeLibs", "true")
    for dependency in list(app):
        name = dependency.get(ANDROID + "name")
        if dependency.tag == "uses-library" and name in FRAMEWORK_JARS:
            app.remove(dependency)
        elif dependency.tag == "uses-native-library" and name and (native / name).is_file():
            app.remove(dependency)
    tree.write(manifest, encoding="utf-8", xml_declaration=True)


def append_dex(work, apk):
    with zipfile.ZipFile(apk, "a", compression=zipfile.ZIP_DEFLATED) as archive:
        numbers = [
            int(match[1] or "1")
            for name in archive.namelist()
            if (match := re.fullmatch(r"classes([0-9]*)\.dex", name))
        ]
        if sorted(numbers) != list(range(1, len(numbers) + 1)) or not numbers:
            raise ValueError("expected consecutive DEX files in the rebuilt camera APK")
        for number, jar in enumerate(FRAMEWORK_JARS, start=len(numbers) + 1):
            archive.write(work / f"{jar}.dex", f"classes{number}.dex")


if __name__ == "__main__":
    command, *paths = sys.argv[1:]
    if command == "stage" and len(paths) == 4:
        stage(*map(Path, paths))
    elif command == "dex" and len(paths) == 2:
        append_dex(*map(Path, paths))
    else:
        sys.exit("Expected stage WORK DONOR_SYSTEM STOCK_SYSTEM CODEC_LIB64 or dex WORK APK")
