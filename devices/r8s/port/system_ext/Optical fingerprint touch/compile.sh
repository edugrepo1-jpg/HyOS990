#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

source "${HYOS_ROOT_DIR:?}/scripts/dependencies.sh"
hyos_check_dependencies apk check-deps

relative=priv-app/MiuiSystemUI/MiuiSystemUI.apk
source_apk="$HYOS_PARTITION_DIR/$relative"
decoded="$HYOS_BUILD_DIR/systemui"
output="$HYOS_OUTPUT_DIR/system_ext/$relative"

hyos_audio_ndk_ok || { echo 'Error: the r8s optical mask requires the audio NDK dependency.' >&2; exit 1; }
ndk="$HYOS_AUDIO_NDK_DIR/toolchains/llvm/prebuilt/linux-x86_64/bin"
native="${output%/*}/lib/arm64/libr8sopticalmask.so"
mkdir -p -- "${native%/*}"
"$ndk/aarch64-linux-android31-clang++" -std=c++20 -nostdlib++ -O2 -Wall -Wextra -Werror -fPIC -shared \
    -Wl,--no-undefined -Wl,-soname,libr8sopticalmask.so -o "$native" "$HYOS_MODULE_DIR/optical-mask.cpp" -landroid -llog
composer=lib64/libsurfaceflinger.so
python3 "$HYOS_MODULE_DIR/route-optical-mask.py" \
    "$HYOS_PARTITION_DIR/$composer" "$HYOS_OUTPUT_DIR/system_ext/$composer" "$ndk"
apktool d -q -r -o "$decoded" "$source_apk"
python3 "$HYOS_MODULE_DIR/forward-udfps-touch.py" "$decoded"
biometrics="$decoded/smali/com/android/systemui/biometrics"
install -m 0644 "$HYOS_MODULE_DIR/R8sOpticalMask.smali" "$biometrics/"
mkdir -p -- "$(dirname -- "$output")"
apktool b -q --copy-original -o "$output" "$decoded"
before=$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$source_apk" --classes)
after=$("$HYOS_ROOT_DIR/scripts/dex_info.sh" "$output" --classes)
test "$after" -eq "$((before + 1))"
