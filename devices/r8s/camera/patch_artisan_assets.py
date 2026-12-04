#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Load the Artisan r8s camera feature XML from the APK's own assets."""
import argparse
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET


PACKAGE_PATH = "com/sec/android/app/camera"
ASSET_NAME = "hyos-r8s-camera-feature.xml"
ATTACH = """
.method protected attachBaseContext(Landroid/content/Context;)V
    .locals 0

    invoke-super {p0, p1}, Ldagger/android/b;->attachBaseContext(Landroid/content/Context;)V

    invoke-static {p1}, Lcom/sec/android/app/camera/HyosCameraAssets;->install(Landroid/content/Context;)V

    return-void
.end method
"""


def replace_path(code, register, original):
    anchor = f'    const-string {register}, "{original}"'
    if code.count(anchor) != 1:
        raise ValueError(f"expected exactly one feature path {original} in the donor")
    return code.replace(
        anchor,
        "    invoke-static {}, Lcom/sec/android/app/camera/HyosCameraAssets;->directory()Ljava/lang/String;\n"
        f"\n    move-result-object {register}",
    )


def write_features(source, destination):
    tree = ET.parse(source)
    modes = [node for node in tree.iter("local") if node.get("name") == "SHOOTING_MODE_LIVE_FOCUS"]
    if len(modes) != 1 or modes[0].get("front") not in {"LIVE_FOCUS_LITE", "SELFIE_FOCUS"}:
        raise ValueError("unexpected r8s front portrait mode")
    modes[0].set("front", "SELFIE_FOCUS")
    # HyOS exposes the primary, ultra-wide and telephoto cameras by physical ID.
    # Its current HAL does not expose One UI's seamless rear camera (ID 20).
    seamless = [node for node in tree.iter("local") if node.get("name") == "SUPPORT_SEAMLESS_ZOOM"]
    if len(seamless) != 1:
        raise ValueError("expected one seamless zoom feature in the donor")
    seamless[0].set("value", "false")
    # The donor's default is true when the r8s XML has no override.
    voice = tree.find("local[@name='SUPPORT_VOICE_COMMAND']")
    if voice is None:
        voice = ET.SubElement(tree.getroot(), "local", name="SUPPORT_VOICE_COMMAND")
    voice.set("value", "false")
    tree.write(destination, encoding="utf-8", xml_declaration=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apktool_tree", type=Path)
    parser.add_argument("feature_xml", type=Path)
    args = parser.parse_args()
    root = args.apktool_tree
    app, = root.glob(f"smali*/{PACKAGE_PATH}/CameraApplication.smali")
    loader = root / "smali_classes3/O1/h.smali"
    code = loader.read_text()
    code = replace_path(code, "v4", "/system/cameradata/")
    code = replace_path(code, "v1", "/system/cameradata")
    app_code = app.read_text()
    if "attachBaseContext(" in app_code or ".super Ldagger/android/b;" not in app_code:
        raise ValueError("donor CameraApplication has an unexpected base-context lifecycle")
    loader.write_text(code)
    app.write_text(app_code + ATTACH)
    shutil.copy2(Path(__file__).with_name("HyosCameraAssets.smali"), app.parent)
    write_features(args.feature_xml, root / "assets" / ASSET_NAME)


if __name__ == "__main__":
    main()
