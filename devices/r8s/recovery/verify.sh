#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

platform=$(realpath -- "${1:?Usage: verify.sh FOX_12_1_SOURCE ANDROID_PRODUCT_OUT}")
product_out=$(realpath -- "${2:?Pass the r8s product output.}")
image="$product_out/recovery.img"
unpacker="$platform/vendor/recovery/tools/magiskboot"
mtp=system/lib64/libtwrpmtp-ffs.so
adb=system/bin/adbd

[[ -x $unpacker ]] || { echo 'OrangeFox host magiskboot is missing.' >&2; exit 1; }
[[ -f $image && $(stat -c %s "$image") == 69009408 ]] ||
    { echo 'Invalid size for the SM-G780F recovery image.' >&2; exit 1; }

scratch=$(mktemp -d "$product_out/.verify-recovery.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
(
    cd -- "$scratch"
    "$unpacker" unpack "$image"
    "$unpacker" cpio ramdisk.cpio "extract $mtp expected-mtp.so" "extract $adb expected-adbd"
    cmp -- expected-mtp.so "$product_out/$mtp"
    cmp -- expected-adbd "$product_out/recovery/root/$adb"
)
printf 'OrangeFox SM-G780F\n'
sha256sum -- "$image"
