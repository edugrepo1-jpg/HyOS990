#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
python3 "$HYOS_MODULE_DIR/allow-optical-buffer.py" "$HYOS_PARTITION_DIR/system/lib64/libui.so"
