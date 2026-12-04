#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

hyos=$(cd -- "${BASH_SOURCE[0]%/*}/../../.." && pwd)
fox=$(realpath -- "${1:?Usage: devices/r8s/recovery/build.sh ORANGEFOX_Y2S_SOURCE FOX_12_1_SOURCE}")
platform=$(realpath -- "${2:?Pass a synced OrangeFox 12.1 source directory.}")
jobs=${ORANGEFOX_JOBS:-16}
[[ $jobs =~ ^[1-9][0-9]*$ ]]
[[ -f $platform/build/envsetup.sh && -f $platform/bootable/recovery/partitionmanager.cpp ]]

tree="$fox/device/samsung/r8s"
[[ -d $tree ]] || bash "$hyos/devices/r8s/recovery/prepare.sh" "$fox"
cmp -s -- "$hyos/out/kernel/out-lineage/r8s/SHA256SUMS" "$tree/prebuilt/r8s/SHA256SUMS" ||
    { echo 'The prepared tree uses another kernel. Prepare a fresh device tree.' >&2; exit 1; }
(cd "$tree/prebuilt/r8s" && sha256sum -c SHA256SUMS)
(cd "$tree/recovery/root/vendor" && sha256sum --quiet -c TEE-SHA256SUMS)

changes=("$fox"/patches/bootable_recovery/*.patch "$hyos"/devices/r8s/recovery/patches/*.patch)
patch_hash() {
    sha256sum -- "$@" | cut -d ' ' -f1 | sha256sum | cut -d ' ' -f1
}
current_hash=$(patch_hash "${changes[@]}")
stamp="$platform/.hyos-r8s-recovery-patches"
applied=0
if [[ -f $stamp ]]; then
    previous_hash=$(cat "$stamp")
    for (( count=${#changes[@]}; count > 0; count-- )); do
        if [[ $(patch_hash "${changes[@]:0:count}") == "$previous_hash" ]]; then
            applied=$count
            break
        fi
    done
    (( applied > 0 )) || { echo 'An applied recovery patch changed. Use a fresh source tree.' >&2; exit 1; }
fi
for change in "${changes[@]:applied}"; do
    if patch --dry-run --reverse --force -s -p1 -d "$platform/bootable/recovery" < "$change" >/dev/null; then
        continue
    fi
    patch --forward -p1 -d "$platform/bootable/recovery" < "$change"
done
printf '%s\n' "$current_hash" > "$stamp.tmp"
mv -- "$stamp.tmp" "$stamp"

# Keep OrangeFox's boot tool backup and installer manifest in this build's
# output tree on shared builders.
vendor_script="$platform/vendor/recovery/OrangeFox_vendor.sh"
if grep -Eq '/tmp/(fox_build_tmp|oFox00\.tmp)' "$vendor_script"; then
    sed -i -e 's@/tmp/fox_build_tmp@${OUT}/fox-build-tmp@g' \
           -e 's@/tmp/oFox00\.tmp@${OUT}/fox-artifacts.tmp@g' "$vendor_script"
fi

mkdir -p "$platform/device/samsung/r8s"
rsync -a --delete -- "$tree/" "$platform/device/samsung/r8s/"
cd -- "$platform"
export FOX_VARIANT=r8s
export BUILD_USERNAME=hyos990
open_files=$(ulimit -Sn)
if [[ $open_files != unlimited ]] && (( open_files < 16000 )); then
    ulimit -Sn 16000
fi
# envsetup and lunch query unset variables and handle errors themselves.
set +eu
# A final optional command in OrangeFox's envsetup may return 1 after loading.
source build/envsetup.sh
declare -F lunch >/dev/null && declare -F mka >/dev/null || exit 1
lunch twrp_r8s-eng || exit 1
mka -j"$jobs" adbd libtwrpmtp-ffs || exit 1
set -eu

product_out="$platform/out/target/product/r8s"
# The incremental image rule can keep the previous ramdisk's MTP library even
# after rebuilding the shared module. Stage its matching copy before packing.
mtp_library="$product_out/system/lib64/libtwrpmtp-ffs.so"
ramdisk_mtp="$product_out/recovery/root/system/lib64/libtwrpmtp-ffs.so"
if ! cmp -s -- "$mtp_library" "$ramdisk_mtp"; then
    install -D -m 0644 -- "$mtp_library" "$ramdisk_mtp"
    rm -f -- "$product_out/obj/PACKAGING/recovery_intermediates/ramdisk_files-timestamp"
fi
set +eu
mka -j"$jobs" recoveryimage || exit 1
set -eu
cmp -- "$mtp_library" "$ramdisk_mtp"

image="$product_out/recovery.img"
[[ $(stat -c %s "$image") == 69009408 ]]
printf 'OrangeFox SM-G780F\n'
sha256sum -- "$image"
