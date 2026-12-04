#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

if [[ $# != 4 ]]; then
    echo "Usage: $0 DONOR_SYSTEM R8S_STOCK_SYSTEM IMAGECODEC_LIB64 OUTPUT_DIRECTORY" >&2
    exit 2
fi

camera_dir=$(cd -- "${BASH_SOURCE[0]%/*}" && pwd)
repo=$(cd -- "$camera_dir/../../.." && pwd)
donor=$(realpath "$1")
stock=$(realpath "$2")
codec=$(realpath "$3")
mkdir -p -- "$4"
output=$(realpath "$4")
work=$(mktemp -d "$output/artisan-r8s.XXXXXXXX")
echo "Preparing the Artisan test APK in $work" >&2

source "$repo/scripts/dependencies.sh"
hyos_check_dependencies apk check-deps
apk="$donor/priv-app/SamsungCamera/SamsungCamera.apk"
printf '%s  %s\n' 3a4ca45340b683dfddf3af8a524b2f487461ba264c199254e1bc1bc2c1883fdf "$apk" |
    sha256sum --check --strict --status || {
        echo "Expected SamsungCamera 16.5.02.36 from S926BXXSHDZI1." >&2
        exit 1
    }

mkdir "$work/framework" "$work/patches"
apktool if -p "$work/framework" "$donor/framework/framework-res.apk"
apktool d --no-debug-info -p "$work/framework" -o "$work/camera" "$apk"
apktool d --no-debug-info --no-res -o "$work/donor-framework" "$donor/framework/framework.jar"
revision=711a69a78bb6c59bba652d34a30215dc4f51b92c
source_url="https://raw.githubusercontent.com/edugrepo1-jpg/ArtisanROM/$revision"
fetch() {
    local remote=$1 digest=$2 name=${1##*/}
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --retry 3 "$source_url/$remote" -o "$work/patches/$name"
    (cd -- "$work/patches" && printf '%s  %s\n' "$digest" "$name" | sha256sum -c --strict)
}
fetch unica/patches/camera/r8s-legacy-camera.patch 8e35a610461bd25bb4dbf9f8da28a2bfa82c95950720b6a38db1d62f8d69670a
fetch unica/patches/camera/r8s-camera-controls.patch cdce214144c1d3000517286e6372595ea1a372ae8075da3869e23bac2060e756
fetch unica/patches/camera/r8s-front-slow-motion.patch 684ad5bbd40e7b241fa13aeabf4eb7937fc38077bc0ec0fb7eb97310889bfba4
fetch target/r8s/camera/camera-feature.xml 1ad483adad57aa5d9a83c8762cb64d787a31aa58f67bce94e969523d6b92c688

for patch_file in r8s-legacy-camera.patch r8s-camera-controls.patch r8s-front-slow-motion.patch; do
    patch --batch --forward --fuzz=0 -p1 -d "$work/camera" < "$work/patches/$patch_file"
done
python3 -B "$camera_dir/patch_artisan_assets.py" "$work/camera" "$work/patches/camera-feature.xml"
python3 -B "$camera_dir/patch_artisan_storage.py" "$work/camera"
python3 -B "$camera_dir/patch_artisan_floating.py" \
    "$work/camera" "$work/donor-framework" "$stock/etc/floating_feature.xml"
python3 -B "$camera_dir/patch_artisan_region.py" "$work/camera"
python3 -B "$camera_dir/patch_artisan_microphone.py" "$work/camera" "$work/donor-framework"
python3 -B "$camera_dir/assemble_probe.py" stage "$work" "$donor" "$stock" "$codec"
candidate="$work/SamsungCamera-artisan-r8s-test.apk"
apktool b -p "$work/framework" -o "$candidate" "$work/camera"
python3 -B "$camera_dir/assemble_probe.py" dex "$work" "$candidate"
"$repo/scripts/sign_apk.sh" sign "$candidate"
unzip -tq "$candidate"
apksigner verify "$candidate"
sha256sum "$candidate"
