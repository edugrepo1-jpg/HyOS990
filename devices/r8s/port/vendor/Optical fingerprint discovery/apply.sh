#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

# Keep the Goodix AIDL path and optical brightness handling while adding the
# HyperOS acquire events and Xiaomi fingerprint extension from the base HAL.
bash "${HYOS_ROOT_DIR:?}/platforms/exynos990/port/vendor/LineageOS/fingerprint/apply.sh"

sepolicy="$HYOS_PARTITION_DIR/etc/selinux"
version=$(tr -d '[:space:]' < "$sepolicy/plat_sepolicy_vers.txt")
version=${version//./_}
vendor_policy="$sepolicy/vendor_sepolicy.cil"
contexts="$sepolicy/vendor_property_contexts"
type=hyos_r8s_optical_fp_prop

# The Xiaomi Settings gate reads the sensor vendor before starting enrollment.
# Use a dedicated context for the five properties consumed by the optical UI.
if grep -qF "$type" "$vendor_policy"; then
    printf 'Error: the r8s optical fingerprint property policy is already present.\n' >&2
    exit 1
fi
if grep -Eq '^(persist\.vendor\.sys\.fp\.|ro\.hardware\.fp\.)(vendor|fod(\.c|\.location\.X_Y|\.size\.width_height)?)?[[:space:]]' "$contexts"; then
    printf 'Error: conflicting optical fingerprint property contexts.\n' >&2
    exit 1
fi
{
    printf '(type %s)\n(roletype object_r %s)\n' "$type" "$type"
    for attribute in property_type vendor_property_type vendor_public_property_type; do
        printf '(typeattributeset %s (%s))\n' "$attribute" "$type"
    done
    for domain in vendor_init system_server system_app platform_app priv_app surfaceflinger; do
        printf '(allow %s_%s %s (file (read getattr map open)))\n' "$domain" "$version" "$type"
    done
    printf '(allow vendor_init_%s %s (property_service (set)))\n' "$version" "$type"
} >> "$vendor_policy"

cat >> "$contexts" <<'EOF'
persist.vendor.sys.fp.vendor u:object_r:hyos_r8s_optical_fp_prop:s0 exact string
ro.hardware.fp.fod u:object_r:hyos_r8s_optical_fp_prop:s0 exact bool
ro.hardware.fp.fod.c u:object_r:hyos_r8s_optical_fp_prop:s0 exact bool
persist.vendor.sys.fp.fod.location.X_Y u:object_r:hyos_r8s_optical_fp_prop:s0 exact string
persist.vendor.sys.fp.fod.size.width_height u:object_r:hyos_r8s_optical_fp_prop:s0 exact string
EOF
