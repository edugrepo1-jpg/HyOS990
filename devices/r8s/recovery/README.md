# OrangeFox for the Galaxy S20 FE Exynos

The recovery image targets the SM-G780F (`r8s`) with the HyOS990 LineageOS
vendor. The phone has a dedicated 69,009,408-byte recovery partition. HyOS990
uses Virtual A/B logical partitions inside `super` with a shared physical boot
image on this device.

The older public [r8s device tree](https://github.com/shine911/android_device_samsung_r8s_orange_fox/blob/android-11/BoardConfig.mk)
disables FBE and metadata decryption. A [community report](https://github.com/Arian04/android-hid-client/issues/91)
describes a boot loop with an older OrangeFox linked on XDA. It mentions FBE as a
possible cause. These are separate findings.

## Build

Use the [At30c OrangeFox device tree](https://github.com/At30c/OrangeFox_y2s/tree/f67c0fcc5b7f6e37e1fadfe768f0dc1c5dee37dc)
as the Apache-2.0 source for the recovery configuration and USB patches. Sync
the [OrangeFox 12.1 platform](https://gitlab.com/OrangeFox/sync) to a separate
directory on the build server. The r8s build uses the GM Image, DTB and DTBO from
`out/kernel/out-lineage/r8s` and the LineageOS r8s vendor extracted for the ROM.
Build the HIDL Gatekeeper first with the same vendor and kernel build workspace.

```sh
bash scripts/gatekeeper_build.sh r8s
ORANGEFOX_JOBS=24 bash devices/r8s/recovery/build.sh /path/to/OrangeFox_y2s /path/to/fox_12.1
```

The result is `$ANDROID_PRODUCT_OUT/recovery.img`. The build unpacks the final
image and compares its MTP library and `adbd` with the built files. Before
deploying, verify the boot header, AVB footer, r8s kernel and DT images, and the
TEEGRIS binaries in the ramdisk. Save a confirmed backup of the active recovery
before replacing it.

The build can reuse this output tree when a patch is appended to the recorded
patch series. Editing an already applied patch requires a fresh source tree.

## Device checks

- Verify display, brightness, touch and repeat recovery boot on the SM-G780F.
- Verify that adb and MTP can copy a file and that adb sideload opens.
- After unlocking encrypted data with the Android PIN, open and cancel
  Sideload twice. Verify a normal ORS command still works after each cancel.
  Check that a request rejected while a recovery operation is active does
  not block the next request or the touch interface.
- Verify recovery can find the previous unsuffixed layout and the HyOS990
  `*_a` layout. Check that `ro.boot.slot_suffix` is empty before entering sideload.
- After HyOS990 boots with a configured PIN, verify metadata encryption and
  PIN-protected storage access after a cold recovery boot. Test formatting
  separately when data can be erased and verify project quotas and casefold.
