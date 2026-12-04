#!/usr/bin/env bash
set -Eeuo pipefail

version=v1.3.0
archive="${HYOS_BUILD_DIR:?}/FingerprintCataloge.apk"
url="https://github.com/custombeta/fingerprint-cataloge/releases/download/$version/app-release.apk"
digest=e2087f2f6dfd70b30cd9df82cccbc56d9c12345780a5f925adbcf10fa83ff8b3

curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --retry 3 --output "$archive" "$url"
printf '%s  %s\n' "$digest" "$archive" | sha256sum --check --strict
apksigner verify "$archive"

install -D -m 0644 "$archive" \
    "${HYOS_OUTPUT_DIR:?}/product/data-app/FingerprintCataloge/FingerprintCataloge.apk"
