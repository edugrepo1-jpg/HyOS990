#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

source "${HYOS_ROOT_DIR:?}/scripts/dependencies.sh"
hyos_check_dependencies apk check-deps

relative=priv-app/MiuiCamera/MiuiCamera.apk
original="$HYOS_PARTITION_DIR/$relative"
decoded="$HYOS_BUILD_DIR/camera"
output="$HYOS_OUTPUT_DIR/product/$relative"

apktool d -q -r -o "$decoded" "$original"
python3 "$HYOS_MODULE_DIR/patch_camera.py" "$decoded"
mkdir -p -- "${output%/*}"
apktool b -q --copy-original -o "$output" "$decoded"
test "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$original" --classes)" = \
     "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$output" --classes)"
