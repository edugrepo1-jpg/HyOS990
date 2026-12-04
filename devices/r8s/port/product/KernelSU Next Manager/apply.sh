#!/usr/bin/env bash
set -Eeuo pipefail

cd -- "${HYOS_PARTITION_DIR:?}"
sha256sum --check --strict --status "${HYOS_MODULE_DIR:?}/SHA256SUMS" || {
    echo "The bundled KernelSU Next Manager APK failed SHA-256 verification." >&2
    exit 1
}
