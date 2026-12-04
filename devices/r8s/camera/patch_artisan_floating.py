#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Port the firmware's app-facing camera feature service into the camera APK."""
import argparse
from pathlib import Path
import re
import xml.etree.ElementTree as ET


OEM = "com/samsung/android/feature"
PATH_LOAD = '    const-string v2, "/system/etc/floating_feature.xml"'
PATH_OVERRIDE = """    invoke-static {}, Lcom/sec/android/app/camera/HyosCameraAssets;->floatingFeatures()Ljava/lang/String;

    move-result-object v2"""
VISIBILITY = re.compile(r"(?m)^(\.(?:method|field) [^\n]*?)\b(?:blacklist|whitelist|greylist(?:-max-\w+)?|test-api) ")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apktool_tree", type=Path)
    parser.add_argument("framework_tree", type=Path)
    parser.add_argument("floating_xml", type=Path)
    args = parser.parse_args()
    root = args.apktool_tree
    output = root / f"smali_classes3/{OEM}"
    output.mkdir(parents=True, exist_ok=True)
    for name in ("SemFloatingFeature", "IFloatingFeature", "SemCscFeature", "SemCscFeature$SemCscFeatureHolder",
                 "SemCscFeature-IA"):
        candidates = list(args.framework_tree.glob(f"smali*/{OEM}/{name}.smali"))
        if name.endswith("-IA") and not candidates:
            continue
        source, = candidates
        code = VISIBILITY.sub(r"\1", source.read_text())
        if name == "SemFloatingFeature":
            if code.count(PATH_LOAD) != 1:
                raise ValueError("unexpected floating-feature loader in the stock framework")
            code = code.replace(PATH_LOAD, PATH_OVERRIDE)
        (output / source.name).write_text(code)

    features = ET.parse(args.floating_xml).getroot()
    for feature in list(features):
        if not feature.tag.startswith("SEC_FLOATING_FEATURE_CAMERA_"):
            features.remove(feature)
    if not len(features):
        raise ValueError("stock floating-feature XML has no camera flags")
    ET.ElementTree(features).write(
        root / "assets/hyos-r8s-floating-feature.xml", encoding="utf-8", xml_declaration=True
    )


if __name__ == "__main__":
    main()
