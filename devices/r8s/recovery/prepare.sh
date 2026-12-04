#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Prepare an r8s device tree from At30c's Apache-2.0 OrangeFox tree and local build outputs.
set -Eeuo pipefail

hyos=$(cd -- "${BASH_SOURCE[0]%/*}/../../.." && pwd)
fox=${1:?Usage: devices/r8s/recovery/prepare.sh ORANGEFOX_Y2S_SOURCE}
fox=$(realpath -- "$fox")
device="$fox/device/samsung/r8s"
kernel="$hyos/out/kernel/out-lineage/r8s"
gatekeeper="$hyos/out/gatekeeper/r8s"
shopt -s nullglob
vendors=("$hyos"/out/extract/lineage/r8s/*/fs/vendor)

[[ -f $fox/device/samsung/y2s/BoardConfig.mk && -f $fox/scripts/import_tee.sh ]]
[[ ! -e $device ]] || { echo "Device tree already exists: $device" >&2; exit 1; }
(( ${#vendors[@]} == 1 )) || { echo 'Expected one extracted LineageOS r8s vendor.' >&2; exit 1; }
vendor=${vendors[0]}
[[ -s $gatekeeper/bin/hw/android.hardware.gatekeeper@1.0-service.teegris ]]
grep -qx 'device=r8s' "$gatekeeper/origin.txt"
grep -qx "vendor=$(basename -- "${vendor%/fs/vendor}")" "$gatekeeper/origin.txt"
(cd "$kernel" && sha256sum -c SHA256SUMS)

staging=$(mktemp -d "$fox/out-r8s.XXXXXXXX")
trap 'rm -rf -- "$staging"' EXIT
tree="$staging/device/samsung/r8s"
mkdir -p "$tree" "$staging/scripts" "$tree/prebuilt/r8s"
for file in Android.mk AndroidProducts.mk BoardConfig.mk device.mk recovery.fstab vendor.prop vendorsetup.sh; do
    cp -- "$fox/device/samsung/y2s/$file" "$tree/$file"
done
cp -- "$fox/device/samsung/y2s/twrp_y2s.mk" "$tree/twrp_r8s.mk"
cp -a -- "$fox/device/samsung/y2s/"{recovery,sepolicy,src} "$tree/"
cp -- "$kernel/"{Image,dtb.img,dtbo.img,origin.txt,SHA256SUMS} "$tree/prebuilt/r8s/"

# Use the SM-G780F hardware layout, the documented 1080x2400 panel, and the
# 2048-byte page size verified against LineageOS and the working r8s TWRP image.
sed -i -e 's/y2slte/r8s/g' -e 's/y2s/r8s/g' "$tree/"*.mk "$tree/vendorsetup.sh" "$tree/recovery.fstab"
sed -i -e 's/TARGET_SCREEN_WIDTH := 1440/TARGET_SCREEN_WIDTH := 1080/' \
       -e 's/TARGET_SCREEN_HEIGHT := 3200/TARGET_SCREEN_HEIGHT := 2400/' "$tree/device.mk"
sed -i -e 's/Galaxy S20+ (r8s\/r8s)/Galaxy S20 FE Exynos (SM-G780F, r8s)/' "$tree/recovery.fstab"
sed -i '/^PRODUCT_MODEL :=/c\PRODUCT_MODEL := SM-G780F' "$tree/twrp_r8s.mk"
sed -i -e 's/BOARD_KERNEL_PAGESIZE := 4096/BOARD_KERNEL_PAGESIZE := 2048/' \
       -e '/^BOARD_MKBOOTIMG_ARGS :=/a\    --base 0x10000000 --kernel_offset 0x00008000 --second_offset 0x00f00000 \\' \
       -e '/^# The panel driver uses the x100 scale/,+1d' \
       -e 's/^TW_MAX_BRIGHTNESS := .*/TW_MAX_BRIGHTNESS := 486/' \
       -e 's/^TW_DEFAULT_BRIGHTNESS := .*/TW_DEFAULT_BRIGHTNESS := 243/' "$tree/BoardConfig.mk"

# Do not make the TWRP hook inspect or rewrite the Android boot partition on startup.
rm -f -- "$tree/recovery/root/system/bin/postrecoveryboot.sh"
# Drop the S20+ audio and haptics firmware from the recovery ramdisk.
rm -rf -- "$tree/recovery/root/vendor/firmware"

# Read encryption and metadata flags from the same vendor used to build HyOS990.
fstab="$vendor/etc/fstab.exynos990"
awk '($2 == "/data" || $2 == "/metadata") && $1 ~ /^\/dev\/block\/by-name\// {print}' "$fstab" > "$staging/encryption.fstab"
[[ $(wc -l < "$staging/encryption.fstab") == 2 ]]
grep -q 'fileencryption=.*v2+inlinecrypt_optimized.*metadata_encryption=' "$staging/encryption.fstab"
awk 'FNR == NR { entry[$2]=$0; next } $2 in entry {print entry[$2]; next} {print}' \
    "$staging/encryption.fstab" "$tree/recovery.fstab" > "$staging/recovery.fstab"
mv -- "$staging/recovery.fstab" "$tree/recovery.fstab"

# The importer checks all paths before replacing the staged blobs and records their origin.
sed -e 's/y2s/r8s/g' -e 's|gk="\$hyos/out/gatekeeper"|gk="$hyos/out/gatekeeper/r8s"|' \
    "$fox/scripts/import_tee.sh" > "$staging/scripts/import_tee.sh"
bash "$staging/scripts/import_tee.sh" "$hyos"
(cd "$tree/recovery/root/vendor" && sha256sum --quiet -c TEE-SHA256SUMS)
init="$tree/recovery/root/init.recovery.exynos990.rc"
# The vendor partition can cover the recovery's /vendor while OrangeFox
# probes it. Wait until that probe is over so init starts the recovery's
# HIDL binary at the path that TEEGRIS expects.
sed -i -e 's/# y2s vendor/# r8s vendor/' \
       -e 's/^on property:vendor\.tzts_daemon=Ready$/on property:vendor.tzts_daemon=Ready \&\& property:orangefox.postinit.status=1/' "$init"
grep -Fxq 'on property:vendor.tzts_daemon=Ready && property:orangefox.postinit.status=1' "$init"

mv -- "$tree" "$device"
printf 'Prepared %s\n' "$device"
