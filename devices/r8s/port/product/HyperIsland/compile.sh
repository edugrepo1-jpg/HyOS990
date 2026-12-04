#!/usr/bin/env bash
set -Eeuo pipefail

version=v3.3.5
name="HyperIsland-$version.apk"
archive="${HYOS_BUILD_DIR:?}/$name"
url="https://github.com/1812z/HyperIsland/releases/download/$version/$name"
digest=1494d0cc40cb0c06e730667fa36d5a64c3485289e391a92772fe652ab7064dbd

curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --retry 3 --output "$archive" "$url"
printf '%s  %s\n' "$digest" "$archive" | sha256sum --check --strict
apksigner verify "$archive"

install -D -m 0644 "$archive" "${HYOS_OUTPUT_DIR:?}/product/data-app/HyperIsland/HyperIsland.apk"
