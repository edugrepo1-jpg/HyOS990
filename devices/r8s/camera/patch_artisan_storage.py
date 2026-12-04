#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Map the Artisan camera's volume calls to the HyperOS storage service."""
import argparse
from pathlib import Path
import re
import shutil


APP = "com/sec/android/app/camera"
STORAGE = f"L{APP}/HyosCameraStorage;"
SYSTEM_VOLUME = "Landroid/os/storage/StorageVolume;"
ATTACH_ANCHOR = f"    invoke-static {{p1}}, L{APP}/HyosCameraAssets;->install(Landroid/content/Context;)V"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apktool_tree", type=Path)
    root = parser.parse_args().apktool_tree
    app, = root.glob(f"smali*/{APP}/CameraApplication.smali")
    code = app.read_text()
    if code.count(ATTACH_ANCHOR) != 1:
        raise ValueError("expected one app-local camera initializer")
    replacements = {"semGetSubSystem": "subsystem", "semGetPath": "path"}
    pattern = re.compile(
        r"invoke-virtual(?P<range>/range)? (?P<registers>[^\n]+), "
        + re.escape(SYSTEM_VOLUME)
        + r"->(?P<method>semGetSubSystem|semGetPath)\(\)Ljava/lang/String;"
    )

    def replace_call(match):
        method = replacements[match["method"]]
        dispatch = match["range"] or ""
        return f"invoke-static{dispatch} {match['registers']}, {STORAGE}->{method}({SYSTEM_VOLUME})Ljava/lang/String;"

    changes = {}
    found = set()
    for file in root.glob("smali*/**/*.smali"):
        contents = file.read_text()
        for match in pattern.finditer(contents):
            found.add(match["method"])
        modified, count = pattern.subn(replace_call, contents)
        if count:
            changes[file] = modified
    if found != replacements.keys():
        raise ValueError("donor APK is missing the expected Samsung storage calls")
    for file, contents in changes.items():
        file.write_text(contents)
    app.write_text(
        code.replace(
            ATTACH_ANCHOR,
            ATTACH_ANCHOR + f"\n\n    invoke-static {{p1}}, {STORAGE}->install(Landroid/content/Context;)V",
        )
    )
    shutil.copy2(Path(__file__).with_name("HyosCameraStorage.smali"), app.parent)


if __name__ == "__main__":
    main()
