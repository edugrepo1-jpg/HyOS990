# Galaxy S20 FE Exynos (r8s, SM-G780F)

Read the root AGENTS.md and keep device work under this directory. The r8s has
its own vendor and boot firmware. The S20+ device layer is hardware-specific
and r8s does not inherit it.

## Sources and partition layout

- HyOS990 base is `1fb97f7e3244d8c23509347227ed43e5ca416fef`, with the HyperOS
  nezha donor and the Exynos platform modules.
- The official r8s LineageOS 24.0 build from 2026-11-30 pins the device tree
  `1dcaf8f41ff1d82f04bae1d932aff4c44ba4c273`, the common tree
  `4d69724f7a54ec82dd1f1d87b7051eddd23e208d` and the Linux 4.19.325 kernel
  `1a781d0331ae4bf4dea6d99be05af1df8c333310`.
  The vendor ZIP is
  [lineage-24.0-20261130-nightly-r8s-signed.zip](https://mirrorbits.lineageos.org/full/r8s/20261130/lineage-24.0-20261130-nightly-r8s-signed.zip).
  SHA-256 is `b27e12466cc1e57e59cde99208847ecaa827b80794666fdcc0ac94e233fe5cd9`.
- Lineage's verified `super_empty.img` describes a 9,437,184,000-byte physical
  partition and a 9,432,989,696-byte group, with system, system_ext, product
  and vendor. The staged profile keeps the ColorOS r8s group name for the HyOS
  layout. The final eight-partition HyOS snapshot space budget needs checking.
- Use the Lineage r8s boot header, ramdisk provenance and AVB templates. Keep
  the Keymaster version and Samsung DT/DTBO selectors. The r8s DTBO intervals
  are 0–1, 2–4 and 5–255. Check the Virtual A/B marker and the loader handoff.

## ColorOS findings for the r8s port

| Fix family | Treatment on HyOS |
| --- | --- |
| Kernel and boot (`501945a`, `98f53a6`, `0a38aee`, `28ce8b8`, `31bf4f6`) | Keep the hardware boot contract. Compare native/compat syscalls, reclaim, BTF and the OEMCrypto carve-out against the pinned Lineage tree. The tested ColorOS ramdisk is only a reference. |
| UDFPS and touch (`54f371e`, `2ad913f`, `969da7e`, `fc7361d`, `373a0e4`) | Keep the factory calibration mount read-only, retain the r8s optical geometry and qualify vendor gralloc usage bit 34. Implement HBM, pointer state and screen-off enrollment with HyperOS and the r8s vendor. The S20+ QBT2000 HAL and sec_ts Y79A hook are for different hardware. |
| Graphics and power (`43fee1c`, `0b4d398`, `19bc62d`, `4d2402e`, `020bfc3`, `d44a5e1`) | Reuse panel identity, native mode, the Samsung power hint lifecycle and the Sweep clock tables. Exercise HyperOS composer/allocator, thermal caps, boot, suspend and resume. ColorOS framework and shader APK edits require HyperOS-specific equivalents. |
| Charging and gestures (`fb64e67`, `69a71be`, `13c16c9`, `d67d7c0`, `2eb12d1`) | Wired ChargeMax is in the kernel candidate. Validate offline charger/health start order and D2TW on r8s Zinitix/STM controllers. Leave the Lineage current and temperature thresholds in place during the first run. |
| Radio, network and audio (`3548817`, `5f718e2`, `e4a6157`, `20e7f4c`) | Retest an incoming call followed by new carrier and VoIP calls. Compare HyOS's existing TeleService and A2DP fixes. Test Wi-Fi, Bluetooth, hotspot and camcorder microphone routing on the r8s vendor. |
| Camera and NFC (`fa8d7d2`, `600ce7c`, `a38cd14`, `fcf96c2`, `787ac4a`) | Use Samsung physical IDs, lens switching and NFC tag polling as test cases. Oplus Camera APS and ColorOS NFC/SystemUI files are donor-specific. |
| Play Store and DRM (`d0c7f76`, `8143362`, `1f7dad9`) | Check DataLoader library lookup and privapp grants and keep the official vendor components. Verify ARM32 dependencies and DRM independently. |
| Recovery and OTA (`75682ab`, `b062601`, `3c1b9bd`, `10dc03c`) | Keep r8s boot/DTBO provenance checks and model guards. Use HyOS Virtual A/B, Android first-stage snapuserd and an r8s OrangeFox build for recovery. |
| GM Hub, Flux and Duo | ColorOS donor implementations stay in their own port. Use their functional and regression tests if a corresponding HyperOS feature is added. |

## Record

- 2026-12-04 — Tested the supplied legacy Launcher V7 directly on the
  r8s. Package Manager accepted the signed DEX APK and reported
  7.50.06.2534. Home crashed on Android 17 while loading MainApplication
  with Vector and Zygisk disabled for the trial. The Rust build
  selection remains in place. See `hyperos-mods.md`.

- 2026-12-04 — Added compact native Dock defaults for the r8s, with a
  54 dp horizontal margin and a −16 dp height adjustment. The boot
  service only fills unset owner settings. Users retain separate width
  and height controls in HyperLauncherExt. Checked setting paths and
  preservation of explicit values offline. Visual qualification
  belongs to the next full ROM test.

- 2026-12-04 — Raised built-in speaker gain on the VoIP, communication,
  video call and media paths from 18 to 20 CS35L41 control steps. The
  chosen analog change raises nominal gain by 2 dB even at full volume.
  The speaker's intermediate call and media curve points are 6 dB
  higher than the donor. Digital unity, limiter and temperature
  protection, headset and microphone settings were retained. Checked
  the exact vendor XML and the GM kernel control limits.
- 2026-12-04 — Moved the original HyperLauncherExt APK to product
  priv-app so native Dock settings can be written and Home restarted
  without an Xposed runtime. The launcher provides horizontal margin,
  height and a separate icon offset. Disabled the LSPosed-dependent
  Fingerprint Cataloge and HyperIsland preloads. The changed
  permissions and sizing still need runtime qualification on a full
  build.

- 2026-12-04 — Prepared call volume and WhatsApp background delivery
  for the next r8s build. Extracted the vendor from the installed
  integration build's ZIP and verified its mixer and audio-policy
  layout against the pinned LineageOS configuration. VoIP earpiece
  playback now uses the r8s communication calibration. The speaker
  voice-call curve raises its intermediate points by 3 dB and keeps
  its original endpoints. The patch leaves media, headset and
  microphone settings unchanged. Added a Doze allowlist entry for
  `com.whatsapp`. Notification permission, channels and vendor
  background rules still need to be checked on the handset if delivery
  remains intermittent.

- 2026-12-04 — Selected the pinned Mods Center Screenshot APK for the
  next clean-image validation. Android retains normal precedence for
  already-installed updates. Added signed, removable Fingerprint
  Cataloge 1.3.0 and HyperIsland 3.3.5 preloads. Both stage without
  re-signing and require manual activation in an existing compatible
  runtime. Added a workstation tool for Android's native app rollback
  using eligible updates. Verified APK hashes, the build module list
  and rollback argument handling offline.

- 2026-12-04 — Enabled Mods Center Rust Launcher v1.4 and its original
  HyperLauncherExt 3.9 companion. A full-directory test mount let the
  HyperOS runtime map the candidate's native libraries. The Dock
  changed visually after applying its setting and restarting Home.
  Removed the AOD replacement from the integration and kept Screenshot
  in a disabled module because the existing 1.6.3.47 update wins over
  the supplied 1.6.3.40. The three ZIP staging paths were checked
  independently.

- 2026-12-04 — Qualified the Mods Center v1.1 Control Center on r8s and
  enabled its OS4 APK as a separate default product module. The
  physical test confirmed the redesigned panel by matching the APK
  inode mapped by SystemUI after resolving the test mount visibility.
  The screenshot update took precedence over the supplied older APK,
  the AOD clock was not visible during the screen-off test, and the
  launcher test still mapped stock native code. The three candidates
  remain off. See `hyperos-mods.md` for the device results.

- 2026-12-04 — Enabled the r8s Dynamic Island alignment module. On the
  connected handset the donor overlay resolved the camera center to
  81.023 px; the r8s LineageOS panel reference centers it at 60 px.
  Rebuilt the installed overlay and verified the resource table and ID.
  Added build-time candidates for the four Mods Center app replacements
  and the launcher companion. The candidates require r8s hardware
  qualification before activation. See `hyperos-mods.md`.

- 2026-12-04 — Added a standalone Artisan Samsung Camera 16.5.02.36
  qualification target. It applies Artisan's three r8s patches and
  builds the test APK from pinned Samsung firmware inputs. On HyperOS
  the app reached Android's runtime permission screen after switching
  away from the missing logical camera ID 20. The physical IDs match
  the ColorOS tests. Continue qualification with a live preview on each
  lens, saved photos and video. See `camera/README.md` for the inputs,
  compatibility adaptations and mode checklist.

- 2026-12-04 — Added the SM-G780F OrangeFox 12.1 build under
  `devices/r8s/recovery/`. It uses the compiled r8s GM kernel and matching
  DTB/DTBO, a 2048-byte boot image page size, and a recovery partition size
  checked on the device. The recovery uses the r8s LineageOS FBE v2 flags
  and TEEGRIS components, including the ICCC TA and the r8s HIDL Gatekeeper.
  It inherits the USB and MTP fixes and handles unsuffixed and HyOS990 slot-a
  logical names with a bounded wait. Hardware testing found the automatic
  brightness range was wrong for the panel and Gatekeeper did not start
  automatically during the vendor probe. The device tree uses the verified
  486-unit panel limit and starts Gatekeeper after tzts and the OrangeFox
  vendor probe are ready. The r8s patches also clamp saved brightness
  values, align OpenRecoveryScript sideload cleanup with the GUI and
  preserve recovery's SIGPIPE policy through ADB mode changes.
  The build isolates OrangeFox's temporary files under its output directory
  on shared servers. On-device checks confirmed read-only EROFS mounts,
  a recovery backup matching the partition, rejection of a wrong-model
  test ZIP, and EXT4 and F2FS scratch formatting with casefold and project
  quota on F2FS. The installed build
  `797c5dfbf9651c1619d21caef3fa362f18ed5641d4333ab34cc01e57f683a89e`
  restored ADB and MTP after a test sideload without restarting the recovery
  process. Keymaster and Gatekeeper both started automatically, and TEEGRIS
  loaded the Gatekeeper TA. PIN-protected storage still needs a cold-boot
  test after HyOS990 is installed and encrypted.
  See `recovery/README.md` for sources and tests.

- 2026-12-03 — Started the r8s device layer and a local evaluation tree at
  `out/kernel/lineage-r8s`. Applied HyOS kernel patches 0001–0024, including the
  Virtual A/B selector, KernelSU-Next Legacy at `e5f5ec998de8`, kexec and its
  rollback diagnostics. Y79A patch 0025 targets a controller disabled on r8s.
  Applied the GM ChargeMax V3 driver changes and its wireless detection guard.
  Imported the Ragnarok Sweep r8s series through `973e0b2d0ca1` with the
  matching CPU/GPU clock transitions, thermal behavior and Mali recovery.
  Ragnarok's earlier temporary Valhalla profile was superseded by this series.
- 2026-12-03 — Rebased the GM SuSFS 2.3.0 components onto Lineage as a local
  evaluation commit. The plain candidate remains available independently.
  Source and patch checks passed. Compilation, boot, suspend, charging,
  filesystem behavior and OTA rollback still need verification. The SuSFS
  components retain their original license in the evaluation tree.
- 2026-12-03 — Ported the ColorOS madvise implementation, vmstat slot fix,
  LZ4 zram default and modern BTF kinds. The Lineage kernel already registers
  the videobuf2 wait queue before returning the streaming status. Static
  checks confirmed native syscall slots 436, 440 and 441 and the unchanged
  table size of 442. The two local kernel branches end at `309f285`
  (Lineage plus GM) and `1bb5e56` (SuSFS evaluation).

- 2026-12-03 — Enabled the device in the edugrepo1-jpg fork with a dedicated
  LineageOS vendor catalog, a per-device kernel checkout and the r8s DTBO
  table. The default profile uses the GM series with SuSFS. The GM-only
  control series is stored separately. Both series were applied from the
  pinned source and matched their candidate Git trees.
- 2026-12-03 — Extracted r8s AVB references from Samsung firmware
  G780FXXSOFYJ2. The AP and BL archives carry identical original vbmeta
  images (SHA-256 `f45a60b99cabef0a81ee5ee56bc624362542feeec6e88c630227071a14c530af`).
  Boot, DTBO and ODM AVB descriptors were checked locally. Samsung and
  Lineage DTBOs agree on revision intervals. The Lineage v2 boot image
  round-tripped through bootimg.sh with the same components. The Lineage
  ramdisk contains `system/etc/fstab.exynos990`. The OTA ZIP directory was
  inspected using a range request. Full vendor extraction is pending.
- 2026-12-03 — Added the GitHub Actions workflow to compile only the r8s
  kernel and publish the complete patched kernel tree on
  `kernel/r8s-gm-v5`. The build artifact includes Image, DTB, DTBO,
  build config, checksums and provenance. The device plan omits the
  resolution switch and eSIM-specific modules. The optical fingerprint
  integration, radio calls, boot, OrangeFox handoff and Virtual A/B
  install and rollback need separate validation before packaging a ROM.
- 2026-12-03 — Routed the r8s Updater and release preparation to the
  fork's GitHub Releases. OTA preparation checks device, target build and
  incremental source metadata. Saved bases use per-device directories so
  the same version can be prepared for the r8s and S20+ independently.
- 2026-12-03 — r8s package creation checks the kernel's device, pinned
  LineageOS commit, and the hashes of Image, DTB and DTBO before packaging.
  The bootloader slot wrapper still assumes the S20+ Cirrus haptics firmware.
  The r8s kernel config uses MAX77705. Qualify the r8s loader before testing
  kernel updates through Virtual A/B.
- 2026-12-03 — The wrapper adds the Cirrus firmware only for devices with
  cs40l25 haptics. The r8s requires a real slot kernel and matching postinstall
  script in system.img before building an OTA. On the r8s the postinstall
  fails if prism is missing or the new slot kernel cannot be staged and
  verified. The system image cache includes the embedded boot_slot.img and
  loader.img. Loader sources, hardware boot and rollback still need validation.
- 2026-12-03 — GitHub Actions run 47236144237 compiled the Android kernel
  for r8s, verified KernelSU and SuSFS in the config, and checked Image, DTB
  and DTBO against SHA256SUMS. The workflow can also build the loader kernel
  separately and verify its kexec configuration. Creating the loader boot
  image still uses the external ShitBootloader userspace and build script.
- 2026-12-03 — Reviewed the complete upstream build at `1fb97f7`. The fork
  uses its normal port stages, with the same verified OS4.0.5.0.XPACNXM
  system donor, r8s LineageOS vendor and GM kernel, r8s AVB footers and boot
  template, and the upstream Virtual A/B fstab, first-stage init and payload
  workflow. The shared-boot CI package is for initial integration and keeps a
  single kernel across both logical slots. It skips the loader and leaves
  prism alone. The release path is still gated on the external loader and
  hardware OTA/rollback validation. The loader kernel itself built in run
  47239891562 after disabling RT8547 there (requires the camera stack that
  the loader omits). The Android kernel still includes RT8547.
- 2026-12-03 — Recovery bridge preparation uses the pinned r8s vendor and
  an r8s-specific output, avoiding accidental use of the S20+ vendor.
  `audio_build.sh r8s --stage host` builds only the host HIDL generator,
  which `gatekeeper_build.sh r8s` uses. The actual OrangeFox tree and CE
  decryption must be validated separately. The official r8s tree declares
  optical UDFPS at (540, 2144), radius 100. The maintained vendor HAL stays
  in place until the HyperOS optical brightness path is validated.
- 2026-12-03 — Compared the GitHub workflow against the upstream workstation
  build. The fork now logs the donor download, HyperOS extraction and
  LineageOS extraction separately. Before assembling the recovery ZIP it
  checks that all eight images fit the r8s dynamic partition group. The
  shared-boot integration package omits the OTA feed. The loader variant
  requires the per-slot boot image in the recovery ZIP.
- 2026-12-03 — The ROM workflow can reuse a specific successful r8s kernel
  run, or build the same GM kernel on GitHub from the version in the checkout.
  The ROM job verifies the resulting source pin, device, config and hashes.
- 2026-12-03 — Kept the donor archive on the runner, following the upstream
  extractor. The first-stage ramdisk script reads `init_boot.img` from that
  archive after extraction. CI checks the ramdisk during donor extraction so
  an incompatible image fails before port assembly.
- 2026-12-03 — The GitHub runner can download the same pinned donor over six
  HTTPS connections. The downloader retains the original MD5 requirement and
  keeps parallel partial files separate from curl partials. The single-connection
  path remains available for comparison or CDN throttling.
- 2026-12-04 — ServerHive built the GM kernel and verified Image, DTB and
  DTBO. The official r8s vendor shipped the HIDL 4.0 mapper and allocator
  with the native SLSI HWC3. Disable the S20+ AIDL graphics bridge on r8s
  because its gralloc1 backend is absent. Keep the shared ION compatibility
  rules until the actual graphics and camera paths are tested on-device.
  The r8s vendor has no vendor_fp_prop. Apply the ultrasonic property
  rule only on QBT2000 devices; the other SELinux rules remain validated.
- 2026-12-04 — Found that a fresh build missed the D8 launcher when
  compiling the bundled Updater. The Android SDK build-tools version is
  already pinned; the main APK dependency group now installs it and checks
  for javac before the ROM build.
- 2026-12-04 — Built HyOS990 0.2.7 for SM-G780F on ServerHive from
  `19f2f9a`. Verified the recovery ZIP integrity, the G780F installer
  guard, the eight logical images (7,584,436,224 bytes within the group
  limit), and compared the kernel, DTB and DTBO in the ZIP with the GM
  build. The composed SELinux policy compiled in policy format 30.
  `HyOS990_r8s_20261204.zip`: 6,637,931,466 bytes, SHA-256
  `9aec20e07577c5c373a5ce6eb1eed5a18abb0f16585fc8d5ad3780a00427c0fe`.
  This is the shared-boot integration package. Hardware boot, OrangeFox
  compatibility and the production OTA path still require validation.
- 2026-12-04 — OrangeFox installed all eight images and the original ZIP's
  boot, DTBO and vbmeta matched the device readback. The first Android boot
  returned to recovery after `apexd` failed to activate compressed APEXes
  and init could not start the Conscrypt BoringSSL self-test. On the r8s
  Lineage vendor, the new device module installs the signed `original_apex`
  from each CAPEX before building `system.img`. It verifies archive
  integrity and identical public keys before replacing any container.
  ServerHive rebuilt `system.img` with all 24 originals. OrangeFox applied
  that image to `system_a`, and its size and SHA-256 matched the server
  image. The APEX self-test remains enabled.
- 2026-12-04 — HyOS990 0.2.7 reached `sys.boot_completed=1` on the
  SM-G780F with GM kernel 4.19.325 and KernelSU/SuSFS in the running
  config. Android reported file-based encryption. OrangeFox validated
  the metadata mapping and decrypted user 0 with the Android PIN. The
  SHA-256 of a file created in Android and read from CE storage matched.
  The One UI 9 camera [inventory](camera-oneui9.md) records the donor
  revision, feature flags, the shared lens IDs and the dependency checks.
- 2026-12-04 — The device test exposed optical enrollment in Settings.
  The Goodix HAL started enrollment and SystemUI received taps in the
  `gxzw_touch` window. No AIDL pointer callback or enrollment progress
  appeared. The donor `MiuiGxzwIconView.onTouch` consumes the touch and
  leaves the optical path to its original hardware callbacks. The r8s
  accepted the same 440,2044–640,2244 touch rectangle used in ColorOS
  and accepted and read back both ColorOS mask-brightness values.
  The backup's `R8sFingerprintCompat` sends Samsung down and up
  requests through HIDL. The LineageOS AIDL session already forwards
  these requests. The HyOS `FingerprintService` received the Android
  controller but returned immediately after its permission check,
  leaving the provider without an overlay. The r8s module restores
  AOSP's provider registration and retains the permission check.
  The modified services JAR rebuilt with the original class count.
- 2026-12-04 — Regression check against the December 3 release notes.
  NFC reported enabled with the Samsung HAL, with physical tag reads
  still pending. Mi Shop, Youpin and Duokan Reader remained present
  under `/data/app` after the clean installation. The device debloat
  module removes their three checked product preload directories.
  The face enrollment
  activity was present and no face sensor was registered in
  BiometricService. Wallpaper and lock-screen editor interactions,
  touch sensitivity and SurfaceFlinger privacy rendering still need
  hands-on checks. The r8s does not advertise eSIM. The x1slte dual-SIM
  issue is outside this r8s validation.
- 2026-12-04 — The initial Wi-Fi test timed out waiting for `wlan0`.
  The Samsung MAC loader invoked a vendor toolbox command denied by the
  composed policy. Allowing that command alone left the Android HAL
  timing out. Directly triggering the kernel loader in OrangeFox with
  the ROM vendor mounted read-only created `wlan0`, `wlan1` and `p2p0`.
  A vendor trigger tied to `init.svc.macloader` was denied access to
  that private property. In the final test, the existing Wi-Fi init
  action uses `exec_start macloader` with a 15-second service timeout
  and then writes the same boot node. Its SELinux write permission is
  limited to that node, and the original factory MAC copy runs first.
  Android exposed all three interfaces, started the original LineageOS
  supplicant and found 17 networks on the SM-G780F. Android confirmed
  association and marked the Wi-Fi network as validated for internet.
- 2026-12-04 — Recovery reproduced a busy ORS response followed by an
  ADB client waiting indefinitely and Sideload taps being rejected. The
  recovery was still on after unlocking FBE. The updater from the
  verified ZIP installed the system image directly as a workaround.
  The recovery change resets the reply stream after a busy response,
  opens the response without blocking on a disconnected client, and
  waits for the exact MTP child when switching USB modes. It also clears
  the action state when thread creation fails. A host FIFO test passed
  the busy reply, next command and oversized input checks.
- 2026-12-04 — Tapping ADB Sideload from Advanced still blocked in the
  recovery action thread. The menu synchronously ran `twrp xset` against
  the ORS channel while the original action was active. The MTP child
  also inherited an open ORS response descriptor during the USB restart.
  The menu now reads `init.svc.adbd` directly, and MTP closes the inherited
  command descriptors before starting. The first incremental image kept
  an obsolete MTP library. With the matching library mounted in recovery,
  the user opened Sideload after PIN unlock and the r8s installed the
  Goodix vendor test ZIP from the UI. The vendor partition digest matched.
  The build stages the matching library before packing the recovery.
  The resulting image (`643c6b27…`) cold-booted from the recovery
  partition with its packaged library, accepted the Android PIN, opened
  Sideload from Advanced and installed the SystemUI test partition. The
  recovery returned to normal USB ADB and the flashed partition digest
  matched the server artifact before rebooting into Android.
- 2026-12-04 — Compared all 25 upstream kernel patches at `dc43ae0`.
  The r8s carries the first 24 byte for byte, including the boot fallback,
  OIS fix and AF_VSOCK. The remaining patch is specific to the Y79A
  touchscreen. The compiled r8s config enables Zinitix ZT7650 and STM
  FTS5CU56A and leaves Y79A disabled.
- 2026-12-04 — The Goodix HAL built against the r8s vendor and booted
  with the Xiaomi extension registered. Enrollment reached the native
  acquired code 10001 and received no pointer events. Android loaded
  `/product/etc/device_features/nezha.xml` through `FeatureParser` and
  advertised optical sensor 0. WindowManager showed `gxzw_touch` above
  the active `UdfpsControllerOverlay`. The Xiaomi window received the
  repeated down and up events and its touch handler consumed them.
  Forwarding the MotionEvent through the existing controller restored
  the HAL pointer calls and started optical captures on the device.
  The captures still returned insufficient image quality and the
  HAL did not create a template. The vendor display callback is absent
  in this donor. Lineage and ColorOS both use Samsung graphics buffer
  usage bit 34 for the optical illumination.
  A narrow Gralloc4 correction allowed an isolated on-device buffer
  allocation, lock and write with that bit. The candidate SystemUI
  uses a white mask layer only during a validated optical press, and
  the vendor lets the Goodix HAL observe the panel brightness before
  sending its capture command.
- 2026-12-04 — Compared the optical path with the ColorOS r8s backup and
  the One UI 9 and One UI 8.5 ports. The ColorOS validation records
  742 nits with EA8079 target 450, touch rectangle 440,2044–640,2244 and
  the donor fingerprint dim layer disabled. One UI 9 commit
  `67d8afa93f09` also uses a dedicated optical buffer. One UI 8.5
  reuses Samsung's native optical UI and the SehLights backport.
  Reapplying the ColorOS values and making HyperOS's HBM overlay
  transparent improved the Goodix capture at high ordinary screen
  brightness, but enrollment still stopped at native remaining 35.
  SurfaceFlinger showed the white mask in DEVICE composition, and
  Goodix still timed out waiting for actual mask brightness.
  On the Lineage r8s vendor, the SLSI framebuffer path converts the
  Composer layer marker 255 to the kernel fingerprint window state.
  Match only the SystemUI-owned press layer on layer stack 0 and send
  this marker at the Composer boundary. The binary patch is guarded by
  the exact HyperOS ELF hash and original instructions. An ARM64
  execution harness checked the expected marker and preserved the
  original Z order for other UIDs, names, layer stacks and types.
  On-device HWC reported Z=255 and the kernel logged 742 nits for
  the calibrated high-brightness mask. The initial version sent that
  marker on the white circle itself. The user saw the display brighten
  without a visible circle, and enrollment still stopped.
  The supplied OptiFix r8s v1.4 uses the same target 450 and disables
  ColorOS's dim layer. Its optional FlashGuard uses 75% compensation
  with a 100 px radius centered at 540,2144. The HyperOS candidate
  sends the hardware marker on a separate small layer outside the
  optical area and displays the white spot and compensation together
  in one transaction. HyperOS SystemUI applies the OptiFix geometry
  and opacity through its active Android optical session.
  The second on-device test completed enrollment on the SM-G780F at
  the Android-reported 4% ordinary brightness (2.1 nits). The user
  confirmed the circle lit independently and unlocked the phone
  with the newly enrolled print. The kernel showed the 742-nit
  mask during presses. Android reported one template and two
  successful authentications under SELinux enforcing.
- 2026-12-04 — December 3 regression review on the r8s. Wi-Fi routed
  traffic via `wlan0` after the optical changes. The user applied a
  wallpaper or clock in the lock-screen editor and checked the result
  on the lock screen. `libmisurfaceflinger.so` contains the privacy-mode
  cache instruction at 0x636d0, which addresses the repeated warnings
  when the Xiaomi Composer extension is absent. This validates the
  cache change on Exynos.
  The NFC controller activated the card and negotiated ISO-DEP. The
  NDEF probe on that card failed; validation needs a known NDEF tag.
  This test also reproduced the system eSE service crash during
  background startup. Android's temporary allowlist for UID 1068 let
  the service start and register OMAPI. The Samsung NFC module
  now supplies the per-package system configuration for that startup.
  NFC contactless payments and eSE applet access were outside that
  check. This device advertises no eUICC feature, and only one SIM was
  active. The reported x1slte dual-SIM issue belongs to another target.
  The three Xiaomi retail apps are present on the installed 0.2.7
  before debloat. The current r8s source removes their three verified
  preload directories from product on future images.
  BiometricService only registered the Goodix fingerprint sensor.
  The donor face enrollment activity is present with no Face HAL.
  The Xiaomi camera launched and began streaming camera ID 0.
  The Artisan ROM One UI 8.5 camera is now the requested donor for
  the camera port.
- 2026-12-04 — Bundled the latest upstream KernelSU Next Manager CI
  artifact at the time of review, `v3.4.2-402-g4db69eac (33757-6)`,
  as a removable HyperOS preload in `product/data-app/KernelSUNext`.
  The build verifies its SHA-256 and preserves the upstream APK v2
  signature, which matches the kernel's trusted certificate. The
  upstream `legacy` branch for this Linux 4.19 integration is already
  at `e5f5ec998de8`, with the GM kernel reporting
  `v3.4.0-legacy (30401-6)`. The Manager matches UAPI 6.
  The newer `dev` line was used for the Manager APK.
  The SM-G780F showed the Manager running with the built-in Linux 4.19
  kernel and SuSFS 2.3.0. The product-only pipeline on ServerHive
  preserved the APK byte for byte, generated the file contexts and
  rejected a modified APK. Clean-install preload remains to be
  exercised with a complete ROM.
- 2026-12-04 — Verified the Artisan One UI 8.5 r8s SamsungCamera APK
  and identified the exact Samsung firmware used by its successful CI
  build. The HyperOS staging tree has the Samsung camera provider and
  the public Mali OpenCL library. The Camera package requires two
  Samsung Java libraries and six public native libraries missing
  from HyOS990. The camera preflight checks the declared libraries
  and resolves Android absolute symlinks inside the staged partitions.
  See `camera/README.md` for the donor modes and compatibility checks.
- 2026-12-04 — Diagnosed two Xiaomi camera failures on the SM-G780F.
  The Xiaomi app compared the proximity reading with a fixed 3.0
  threshold. The Samsung sensor reports 0.0 near and 1.0 at its
  far limit, making both readings appear near. The r8s camera keeps
  the existing threshold and treats a reading at the advertised
  sensor limit as far. The app also resolved the front selection
  to ID -1 because the Samsung HAL has no Xiaomi camera role tags.
  The r8s module registers the missing primary roles only after
  checking Camera2 lens-facing metadata for IDs 0 and 1. The
  existing donor roles are retained wherever they are available.
  ServerHive rebuilt and signed the APK, preserving its DEX class
  count. The product module removes the donor OAT artifacts.
  The rebuilt APK is signed with HyOS's platform key, which differs
  from the installed Xiaomi camera certificate. Runtime testing
  after a product-image upgrade is still pending.
