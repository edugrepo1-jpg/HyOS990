#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

config=${1:?}
baseline='    write /sys/class/lcd/panel/mask_brightness 319'
if [[ $(grep -Fxc -- "$baseline" "$config") != 1 ]]; then
    printf 'Error: unexpected r8s optical brightness calibration in %s.\n' "$config" >&2
    exit 1
fi

# The r8s EA8079 panel's ColorOS-tested optical target is 450 (742 nits).
# Apply the same sensor rectangle once the touch controller has initialized.
sed -i 's@^    write /sys/class/lcd/panel/mask_brightness 319$@    write /sys/class/lcd/panel/mask_brightness 450@' "$config"
cat >> "$config" <<'RC'

on boot
    write /sys/class/lcd/panel/mask_brightness 450
    write /sys/class/sec/tsp/cmd set_fod_rect,440,2044,640,2244
    write /sys/class/sec/tsp/cmd fod_enable,1,1,0

on property:sys.boot_completed=1
    write /sys/class/lcd/panel/mask_brightness 450
    write /sys/class/sec/tsp/cmd set_fod_rect,440,2044,640,2244
    write /sys/class/sec/tsp/cmd fod_enable,1,1,0
RC
