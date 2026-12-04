#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

python3 -B "${HYOS_MODULE_DIR:?}/../Mods Center app candidates/stage.py" extension \
    "${HYOS_BUILD_DIR:?}" "${HYOS_OUTPUT_DIR:?}"
