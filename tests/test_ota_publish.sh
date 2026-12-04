#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Test of scripts/ota_publish.sh prepare (no network) and of the manifest consistency.
set -Eeuo pipefail
ROOT=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
failed() { printf 'FAILED: %s\n' "$*" >&2; exit 1; }
ota_metadata() {
    local dir=$1 device=$2 version=$3 timestamp=$4 source_version=${5:-}
    mkdir -p "$dir/META-INF/com/android"
    {
        printf 'ota-type=AB\npre-device=%s\npost-build-incremental=%s\npost-timestamp=%s\n' "$device" "$version" "$timestamp"
        if [[ -n $source_version ]]; then printf 'pre-build-incremental=%s\n' "$source_version"; fi
    } > "$dir/META-INF/com/android/metadata"
}
export HYOS_OUT_DIR="$work/out" HYOS_TOOLS_DIR="$ROOT/out/tools" HYOS_OTA_PART_SIZE=4096
mkdir -p "$HYOS_OUT_DIR/package/y2slte" "$work/z"
printf 'version=1.2.3\ndevice=y2slte\nmodel=SM-G985F\ntimestamp=1795000000\n' > "$work/z/hyos_build_info.txt"
head -c 10000 /dev/urandom > "$work/z/data.bin"
(cd "$work/z" && zip -q -0 "$HYOS_OUT_DIR/package/y2slte/HyOS990_y2slte_20261123.zip" hyos_build_info.txt data.bin)
printf 'First change\n\nSecond change  \n' > "$work/changelog.txt"
bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte --changelog "$work/changelog.txt" 2>/dev/null
d="$HYOS_OUT_DIR/ota/y2slte/1.2.3"
m="$d/ota-y2slte.json"
[[ -f $m && -L $HYOS_OUT_DIR/ota/y2slte/latest ]] || failed 'manifest or latest link missing'
zip="$HYOS_OUT_DIR/package/y2slte/HyOS990_y2slte_20261123.zip"
[[ $(jq -r .device "$m") == y2slte ]] || failed device
[[ $(jq -r '.builds[0].version' "$m") == 1.2.3 && $(jq -r '.builds[0].timestamp' "$m") == 1795000000 ]] || failed 'version/timestamp'
[[ $(jq -r '.builds[0].size' "$m") == $(stat -c %s "$zip") ]] || failed size
[[ $(jq -r '.builds[0].md5' "$m") == $(md5sum "$zip" | cut -c1-32) ]] || failed md5
[[ $(jq -r '.builds[0].filename' "$m") == HyOS990_y2slte_1.2.3.zip ]] || failed filename
[[ $(jq -c '.builds[0].changelog' "$m") == '["First change","Second change"]' ]] || failed changelog
n=$(jq '.builds[0].parts | length' "$m"); (( n > 1 )) || failed 'parts'
[[ $(jq '[.builds[0].parts[].size] | add' "$m") == $(stat -c %s "$zip") ]] || failed 'sum of parts'
cat $(jq -r '.builds[0].parts[].url' "$m" | sed "s|^|$d/|") | cmp - "$zip" || failed 'parts do not reassemble the ZIP'
# The same version is not prepared twice; a ZIP without build_info is refused.
if bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte 2>/dev/null; then failed 'repeated version accepted'; fi
(cd "$work/z" && zip -q -0 "$work/none.zip" data.bin)
if bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte --zip "$work/none.zip" 2>/dev/null; then failed 'ZIP without build_info accepted'; fi
if bash "$ROOT/scripts/ota_publish.sh" prepare --device y2s --zip "$zip" 2>/dev/null; then failed 'wrong device accepted'; fi
[[ $(jq -c '.builds[0].payload' "$m") == null ]] || failed 'recovery ZIP got an A/B payload'
# A/B OTA ZIP (scripts/ota_payload.sh layout): picked before the recovery ZIP, with the payload
# properties and the offset of the stored payload.bin in the manifest.
mkdir -p "$HYOS_OUT_DIR/ota/y2slte-lineage" "$work/ab"
{ printf CrAU; head -c 6000 /dev/urandom; } > "$work/ab/payload.bin"
printf 'FILE_HASH=%s\nFILE_SIZE=6004\nMETADATA_HASH=%s\nMETADATA_SIZE=100\n' \
    "$(openssl dgst -sha256 -binary "$work/ab/payload.bin" | base64 -w0)" "$(head -c 100 "$work/ab/payload.bin" | openssl dgst -sha256 -binary | base64 -w0)" \
    > "$work/ab/payload_properties.txt"
printf 'version=1.2.4\ndevice=y2slte\nmodel=SM-G985F\ntimestamp=1795000100\n' > "$work/ab/hyos_build_info.txt"
ab="$HYOS_OUT_DIR/ota/y2slte-lineage/HyOS990_y2slte_1.2.4_ota.zip"
ota_metadata "$work/ab" r8s 1.2.4 1795000100
(cd "$work/ab" && zip -q -0 -X -r "$ab" payload.bin payload_properties.txt hyos_build_info.txt META-INF)
if bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte --zip "$ab" 2>/dev/null; then failed 'wrong pre-device accepted'; fi
[[ ! -e $HYOS_OUT_DIR/ota/y2slte/1.2.4 ]] || failed 'wrong pre-device left prepared files'
unlink "$ab"
ota_metadata "$work/ab" y2slte 1.2.4 1795000100
(cd "$work/ab" && zip -q -0 -X -r "$ab" payload.bin payload_properties.txt hyos_build_info.txt META-INF)
bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte 2>/dev/null || failed 'A/B prepare'
m="$HYOS_OUT_DIR/ota/y2slte/1.2.4/ota-y2slte.json"
off=$(jq -r '.builds[0].payload.offset' "$m")
[[ $(tail -c +$((off + 1)) "$ab" | head -c 6004 | cmp - "$work/ab/payload.bin" && echo same) == same ]] || failed 'A/B payload offset'
[[ $(jq -r '.builds[0].payload.file_size' "$m") == 6004 && $(jq -r '.builds[0].payload.metadata_size' "$m") == 100 ]] || failed 'A/B payload sizes'
[[ $(jq -r '.builds[0].payload.file_hash' "$m") == $(sed -n 's/^FILE_HASH=//p' "$work/ab/payload_properties.txt") ]] || failed 'A/B payload hash'
[[ $(jq -r '.builds[0].filename' "$m") == HyOS990_y2slte_1.2.4.zip ]] || failed 'A/B filename'
echo 'OK: full A/B OTA entry'

# Incremental next to the full A/B ZIP (scripts/ota_payload.sh --base): becomes builds[0].incrementals.
o="$HYOS_OUT_DIR/ota/y2slte-lineage"
rm -f "$o"/HyOS990_*_ota.zip
mkdir -p "$work/full" "$work/inc"
for d in full inc; do
    { printf CrAU; head -c 3000 /dev/urandom; } > "$work/$d/payload.bin"
    printf 'FILE_HASH=%s\nFILE_SIZE=3004\nMETADATA_HASH=%s\nMETADATA_SIZE=50\n' \
        "$(openssl dgst -sha256 -binary "$work/$d/payload.bin" | base64 -w0)" "$(head -c 50 "$work/$d/payload.bin" | openssl dgst -sha256 -binary | base64 -w0)" \
        > "$work/$d/payload_properties.txt"
    printf 'version=1.2.5\ndevice=y2slte\nmodel=SM-G985F\ntimestamp=1795000200\n' > "$work/$d/hyos_build_info.txt"
done
ota_metadata "$work/full" y2slte 1.2.5 1795000200
(cd "$work/full" && zip -q -0 -X -r "$o/HyOS990_y2slte_1.2.5_ota.zip" payload_properties.txt hyos_build_info.txt payload.bin META-INF)
printf 'zip=HyOS990_y2slte_1.2.5_from_1.2.4_ota.zip\nversion=1.2.5\ntimestamp=1795000200\nbase_version=1.2.4\nbase_timestamp=1795000100\n' > "$o/ota_info_from_1.2.4.txt"
mkdir -p "$work/img"
for p in system system_ext product vendor odm mi_ext system_dlkm vendor_dlkm; do head -c 8192 /dev/urandom > "$work/img/$p.img"; done
{ printf 'device=y2slte\nimages=%s\n' "$work/img"; (cd "$work/img" && sha256sum *.img); } > "$o/origin.txt"
increment="$o/HyOS990_y2slte_1.2.5_from_1.2.4_ota.zip"
ota_metadata "$work/inc" y2slte 1.2.5 1795000200 1.2.3
(cd "$work/inc" && zip -q -0 -X -r "$increment" payload_properties.txt hyos_build_info.txt payload.bin META-INF)
if bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte 2>/dev/null; then failed 'incremental with the wrong source version accepted'; fi
[[ $(readlink "$HYOS_OUT_DIR/ota/y2slte/latest") == 1.2.4 &&
   ! -e $HYOS_OUT_DIR/ota/y2slte/1.2.5 &&
   -z $(find "$HYOS_OUT_DIR/ota/y2slte" -name '.prepare.*' -print) ]] || failed 'failed prepare left partial output'
unlink "$increment"
ota_metadata "$work/inc" y2slte 1.2.5 1795000200 1.2.4
(cd "$work/inc" && zip -q -0 -X -r "$increment" payload_properties.txt hyos_build_info.txt payload.bin META-INF)
bash "$ROOT/scripts/ota_publish.sh" prepare --device y2slte 2>/dev/null || failed 'incremental prepare'
m="$HYOS_OUT_DIR/ota/y2slte/1.2.5/ota-y2slte.json"
[[ $(jq -r '.builds[0].filename' "$m") == HyOS990_y2slte_1.2.5.zip ]] || failed 'the full ZIP must stay the build entry'
[[ $(jq -r '.builds[0].incrementals | length' "$m") == 1 ]] || failed 'incremental entry missing'
[[ $(jq -r '.builds[0].incrementals[0] | "\(.base_version) \(.base_timestamp) \(.filename)"' "$m") == '1.2.4 1795000100 HyOS990_y2slte_1.2.5_from_1.2.4.zip' ]] || failed 'incremental base or name'
[[ $(jq -r '.builds[0].incrementals[0].md5' "$m") != $(jq -r '.builds[0].md5' "$m") ]] || failed 'incremental and full share the MD5'
ioff=$(jq -r '.builds[0].incrementals[0].payload.offset' "$m")
[[ $(tail -c +$((ioff + 1)) "$o/HyOS990_y2slte_1.2.5_from_1.2.4_ota.zip" | head -c 3004 | cmp - "$work/inc/payload.bin" && echo same) == same ]] || failed 'incremental payload offset'
ls "$HYOS_OUT_DIR/ota/y2slte/1.2.5/HyOS990_y2slte_1.2.5_from_1.2.4.zip.001" >/dev/null || failed 'incremental parts'
echo 'OK: incremental entry (base, name, MD5, parts and payload)'

# save-base: keep one base per device, with legacy directories preserved.
mkdir -p "$HYOS_OUT_DIR/ota/base/y2slte/1.2.4" "$HYOS_OUT_DIR/ota/base/1.2.4"
bash "$ROOT/scripts/ota_publish.sh" save-base --device y2slte 2>/dev/null || failed 'save-base'
b="$HYOS_OUT_DIR/ota/base/y2slte/1.2.5"
grep -qx 'version=1.2.5' "$b/base.txt" && grep -qx 'timestamp=1795000200' "$b/base.txt" || failed 'base.txt'
(cd "$b" && sha256sum --quiet -c SHA256SUMS) || failed 'saved base hashes'
[[ ! -e $HYOS_OUT_DIR/ota/base/y2slte/1.2.4 && -d $HYOS_OUT_DIR/ota/base/1.2.4 ]] || failed 'legacy base removed or older device base kept'
mkdir -p "$HYOS_OUT_DIR/ota/r8s-lineage" "$work/r8s-img"
for p in "$work/img/"*.img; do printf r8s > "$work/r8s-img/${p##*/}"; done
{ printf 'device=r8s\nimages=%s\n' "$work/r8s-img"; (cd "$work/r8s-img" && sha256sum *.img); } > "$HYOS_OUT_DIR/ota/r8s-lineage/origin.txt"
printf 'version=1.2.5\ndevice=r8s\nmodel=SM-G780F\ntimestamp=1795000200\n' > "$work/full/hyos_build_info.txt"
ota_metadata "$work/full" r8s 1.2.5 1795000200
(cd "$work/full" && zip -q -0 -X -r "$HYOS_OUT_DIR/ota/r8s-lineage/HyOS990_r8s_1.2.5_ota.zip" payload_properties.txt hyos_build_info.txt payload.bin META-INF)
bash "$ROOT/scripts/ota_publish.sh" prepare --device r8s 2>/dev/null || failed 'r8s prepare'
bash "$ROOT/scripts/ota_publish.sh" save-base --device r8s 2>/dev/null || failed 'r8s save-base'
r="$HYOS_OUT_DIR/ota/base/r8s/1.2.5"
cmp "$r/vendor.img" "$work/r8s-img/vendor.img" && cmp "$b/vendor.img" "$work/img/vendor.img" || failed 'same version mixed the r8s and y2slte bases'
# A changed image (rebuilt after the OTA) is refused.
rm -rf "$b"; head -c 10 /dev/urandom >> "$work/img/vendor.img"
! bash "$ROOT/scripts/ota_publish.sh" save-base --device y2slte 2>/dev/null || failed 'save-base accepted a changed image'
[[ ! -e $b ]] || failed 'partial base left after a refusal'
echo 'OK: save-base keeps only the last release and checks the image hashes'
echo 'test_ota_publish: ok'
