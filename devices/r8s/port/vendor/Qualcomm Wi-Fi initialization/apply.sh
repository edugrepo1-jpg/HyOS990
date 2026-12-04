#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail

sepolicy="$HYOS_PARTITION_DIR/etc/selinux"
version=$(tr -d '[:space:]' < "$sepolicy/plat_sepolicy_vers.txt")
version=${version//./_}
vendor_policy="$sepolicy/vendor_sepolicy.cil"
wifi_init="$HYOS_PARTITION_DIR/etc/init/wifi.rc"

# The Samsung macloader invokes vendor cat to copy the factory MAC to sysfs
# before the QCA6390 boot trigger. HyperOS labels it vendor_toolbox_exec.
grep -Fxq '(type macloader)' "$vendor_policy"
grep -Fxq '(type vendor_toolbox_exec)' "$sepolicy/plat_pub_versioned.cil"
old_label='(genfscon sysfs "/kernel/boot_wlan/boot_wlan" (u object_r sysfs_wifi_writable ((s0) (s0))))'
grep -Fxq "$old_label" "$vendor_policy"
test "$(grep -c '^    start macloader$' "$wifi_init")" -eq 1
test "$(grep -c '^service macloader /vendor/bin/hw/macloader$' "$wifi_init")" -eq 1
sed -i '/^(genfscon sysfs "\/kernel\/boot_wlan\/boot_wlan" /s/ sysfs_wifi_writable / hyos_r8s_qca6390_boot_sysfs /' "$vendor_policy"

# Keep the factory MAC copy first. An explicit init command avoids depending on
# the private service-status properties that vendor init cannot observe.
sed -i -f "$HYOS_MODULE_DIR/wifi-init.sed" "$wifi_init"

printf '(allow macloader vendor_toolbox_exec_%s (file (read getattr map open execute execute_no_trans)))\n' \
    "$version" >> "$vendor_policy"
cat >> "$vendor_policy" <<EOF
(type hyos_r8s_qca6390_boot_sysfs)
(roletype object_r hyos_r8s_qca6390_boot_sysfs)
(typeattributeset fs_type (hyos_r8s_qca6390_boot_sysfs))
(typeattributeset sysfs_type (hyos_r8s_qca6390_boot_sysfs))
(typeattributeset rw_fs_type (hyos_r8s_qca6390_boot_sysfs))
(allow macloader hyos_r8s_qca6390_boot_sysfs (file (getattr open write)))
(allow vendor_init_$version hyos_r8s_qca6390_boot_sysfs (file (getattr open setattr write)))
EOF
