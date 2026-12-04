#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

source "${HYOS_ROOT_DIR:?}/scripts/dependencies.sh"
hyos_check_dependencies apk check-deps

relative=priv-app/MiuiSystemUI/MiuiSystemUI.apk
source_apk="$HYOS_PARTITION_DIR/$relative"
decoded="$HYOS_BUILD_DIR/systemui"
output="$HYOS_OUTPUT_DIR/system_ext/$relative"

apktool d -q -r -o "$decoded" "$source_apk"
python3 "$HYOS_MODULE_DIR/forward-udfps-touch.py" "$decoded"
mkdir -p -- "$(dirname -- "$output")"
apktool b -q --copy-original -o "$output" "$decoded"
test "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$source_apk" --classes)" = \
    "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$output" --classes)"
