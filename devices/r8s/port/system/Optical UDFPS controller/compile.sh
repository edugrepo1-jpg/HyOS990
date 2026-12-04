#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

source "${HYOS_ROOT_DIR:?}/scripts/dependencies.sh"
hyos_check_dependencies apk check-deps
source_jar="$HYOS_PARTITION_DIR/system/framework/services.jar"
decoded="$HYOS_BUILD_DIR/services"
output="$HYOS_OUTPUT_DIR/system/system/framework/services.jar"

apktool d -q -o "$decoded" "$source_jar"
mapfile -t wrappers < <(find "$decoded" -path '*/com/android/server/biometrics/sensors/fingerprint/FingerprintService$1.smali')
test "${#wrappers[@]}" -eq 1
python3 "$HYOS_MODULE_DIR/restore-controller.py" "${wrappers[0]}"
mkdir -p -- "$(dirname -- "$output")"
apktool b -q --copy-original -o "$output" "$decoded"
test "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$source_jar" --classes)" = \
    "$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$output" --classes)"
