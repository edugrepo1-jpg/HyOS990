#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

python3 -B "${HYOS_MODULE_DIR:?}/../Mods Center launcher/stage.py" screenshot \
    "${HYOS_PARTITION_DIR:?}" "${HYOS_BUILD_DIR:?}" "${HYOS_OUTPUT_DIR:?}"
