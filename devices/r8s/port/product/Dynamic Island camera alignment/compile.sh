#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

overlay=overlay/DevicesOverlay.apk
work="$HYOS_BUILD_DIR/r8s-devices-overlay"
output="$HYOS_OUTPUT_DIR/product/$overlay"
apktool d -q -s -o "$work" "$HYOS_PARTITION_DIR/$overlay"
python3 -B - "$work/res/values/dimens.xml" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
# At native 1080 × 2400 the LineageOS r8s cutout protection marks
# the optical center at x=540, y=60. Xiaomi's camera is at y=81.
# Keep pixels so the island stays on the lens when display size changes.
pattern = r'(<dimen name="cut_out_center_y">)[^<]+(</dimen>)'
xml, count = re.subn(pattern, r"\g<1>60.0px\g<2>", path.read_text())
if count != 1:
    raise SystemExit(f"{path}: expected one cut_out_center_y dimension")
path.write_text(xml)
PY
mkdir -p -- "${output%/*}"
apktool b -q -o "$output" "$work"
