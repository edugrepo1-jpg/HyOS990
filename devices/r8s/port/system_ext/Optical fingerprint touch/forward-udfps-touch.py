#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Route an actual Xiaomi fingerprint window touch through Android's active overlay."""

import sys
from pathlib import Path


CONTROLLER = "Lcom/android/systemui/biometrics/UdfpsController;"
OVERLAY = "Lcom/android/systemui/biometrics/UdfpsControllerOverlay;"
EVENT = "Landroid/view/MotionEvent;"
BRIDGE = f"""
# The Xiaomi window is above the Android overlay. Reuse Android's own
# request ID, touch bounds, and fingerprint-session pointer dispatch.
.method public static onR8sOpticalTouch({EVENT})V
    .locals 5

    sget-object v0, {CONTROLLER}->r8sController:{CONTROLLER}
    if-eqz v0, :done
    iget-object v1, v0, {CONTROLLER}->mOverlay:{OVERLAY}
    if-eqz v1, :done
    iget-wide v1, v1, {OVERLAY}->requestId:J
    const-wide/16 v3, 0x0
    cmp-long v3, v1, v3
    if-ltz v3, :done
    invoke-static {{v0, v1, v2, p0}}, {CONTROLLER}->-$$Nest$monTouch({CONTROLLER}J{EVENT})Z

    :done
    return-void
.end method
"""


def find_class(tree: Path, suffix: str) -> Path:
    matches = list(tree.glob(f"smali*/{suffix}.smali"))
    if len(matches) != 1:
        raise SystemExit(f"Expected one SystemUI class for {suffix}, found {len(matches)}.")
    return matches[0]


def replace_once(source: str, old: str, new: str) -> str:
    if source.count(old) != 1:
        raise SystemExit(f"Unexpected SystemUI bytecode for {old.splitlines()[0]}.")
    return source.replace(old, new, 1)


def main() -> None:
    tree = Path(sys.argv[1])
    controller = find_class(tree, "com/android/systemui/biometrics/UdfpsController")
    icon = find_class(tree, "com/miui/keyguard/biometrics/fod/MiuiGxzwIconView")
    source = controller.read_text(encoding="utf-8")
    source = replace_once(
        source,
        "# instance fields",
        f"# static fields\n.field private static r8sController:{CONTROLLER}\n\n# instance fields",
    )
    registration = (
        "    invoke-virtual {p2, v1}, Landroid/hardware/fingerprint/FingerprintManager;"
        "->setUdfpsOverlayController(Landroid/hardware/fingerprint/IUdfpsOverlayController;)V"
    )
    source = replace_once(
        source,
        registration,
        registration + f"\n\n    sput-object p0, {CONTROLLER}->r8sController:{CONTROLLER}",
    )
    touch = (
        f".method public final onTouch(Landroid/view/View;{EVENT})Z\n"
        "    .locals 0\n\n"
        "    const/4 p0, 0x1\n\n"
        "    return p0\n"
        ".end method"
    )
    icon_source = replace_once(
        icon.read_text(encoding="utf-8"),
        touch,
        touch.replace("    const/4 p0, 0x1",
                      f"    invoke-static {{p2}}, {CONTROLLER}->onR8sOpticalTouch({EVENT})V\n\n"
                      "    const/4 p0, 0x1"),
    )
    controller.write_text(source + BRIDGE, encoding="utf-8")
    icon.write_text(icon_source, encoding="utf-8")


if __name__ == "__main__":
    main()
