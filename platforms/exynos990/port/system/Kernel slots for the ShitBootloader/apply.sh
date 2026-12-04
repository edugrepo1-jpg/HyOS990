#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
if [[ ${HYOS_DEV_KERNEL_SLOT_REQUIRED:-} == true ]]; then
    script="$HYOS_PARTITION_DIR/system/bin/hyos_kernel_slot"
    grep -Fxq 'require_slot=false' "$script"
    sed -i 's/^require_slot=false$/require_slot=true/' "$script"
fi
