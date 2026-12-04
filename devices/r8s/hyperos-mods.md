# HyperOS 4 customization on SM-G780F

## Dynamic Island

The installed `com.miui.systemui.devices.overlay` resolves
`cut_out_center_y` to 81.023 px. The pinned
[LineageOS r8s panel reference](https://github.com/LineageOS/android_device_samsung_r8s/blob/1dcaf8f41ff1d82f04bae1d932aff4c44ba4c273/rro_overlays/SystemUIOverlayDevice/res/values/config.xml)
centers the front-camera protection path at (540, 60). The default r8s
port module rebuilds `DevicesOverlay.apk` with a 60 px center and
preserves its package, target and resource ID. It uses native pixels
because the r8s has one panel resolution and changing the logical
density does not move the lens. The rebuilt resource table was checked
against the installed overlay.

On 2026-12-04 the physical r8s booted with a separate temporary SystemUI
overlay. KernelSU staged the file but HyperOS exposed a separate
`/product/overlay` mount from `mi_ext`. Mounting the test layer over that
directory let Android scan the APK. Package Manager accepted the
standalone v3 signature after the auxiliary v4 file was removed. With
both overlays enabled, the resource lookup resolved to 60.0 px from the
test overlay. The maintainer then confirmed the timer island was centered
over the lens. The permanent ROM change builds the existing product
overlay and does not use the temporary mount.

## Mods Center candidate apps

| Archive | Candidate for this donor | Device check |
| --- | --- | --- |
| [Rust Launcher v1.4](https://gitlab.com/mods-center/HyperOS-Rust-Launcher-Mod/-/releases/v1.4) | MiuiHome 8.01.02.9258 ARM64 and its separately signed HyperLauncherExt 3.9 app | Home/Recents gestures, dock, widgets, settings persistence and restart. Verify the stock 7755 runtime against the newer Flutter/Rust launcher. |
| [AOD v4.0](https://modscenter.org/modules/HyperOS-AOD) | MIUIAod 2458.3 ARM64. The r8s already advertises doze/AOD. | Screen wake, transition, clocks, editor, notification display and low-brightness fingerprint unlock. Keep full-screen AOD off until panel low-power mode is qualified. |
| [iOS27 control center v1.1](https://modscenter.org/modules/ios-control-center) | The HyperOS 4 plugin matches the donor version 18.3.2.57.0. | Status bar, Control Center, volume, notifications and island behavior before combining with runtime modules. |
| [Screenshot v1.1](https://gitlab.com/mods-center/HyperOS-Screenshot-mod/-/releases/v1.1) | Editor 1.6.3.40, older than the donor 1.6.3.41 and installed update 1.6.3.47. | Test capture, share/edit and save on a clean test build. Check update precedence with the existing user package. |

The candidate r8s modules stage exact APK paths from the four archives
by SHA-256. The build tool signs the four replacement system APKs
using the project key and keeps the original certificate for the
companion. The companion preloads as a normal data app. The Mods Center
runtime installer, permission changes to the theme directory and
full-screen AOD startup scripts are outside this integration.
`HYOS_R8S_MOD_ARCHIVES` optionally points to a directory containing the
supplied ZIPs. The pinned author releases are the default input source.
Both candidate modules are disabled in the normal r8s build pending
device qualification.

## Additional modules

The official HyperIsland, HyperLight and Fingerprint Cataloge APKs
passed SHA-256 and signature checks and installed on the r8s.
NeoZygisk 2.4 and Vector 2.2 booted on the r8s and the Vector daemon
reported API 102. Test scopes and results:

- HyperIsland loaded into SystemUI. The HyperOS notification settings
  code logged `Bad user -1` with the module enabled and disabled.
  The module was left disabled while its features remain unqualified.
- Fingerprint Cataloge loaded into SystemUI. The maintainer applied
  a visual change and verified fingerprint illumination and unlock.
- HyperLight loaded into Settings. The stock Rust launcher started in
  its own HyperOS runtime, but the native HyperLight library was not
  present in its memory maps. Restarting the launcher with root
  permission granted to HyperLight did not apply its dock effect.

- [HyperIsland v3.3.5](https://github.com/1812z/HyperIsland/releases/tag/v3.3.5)
  is the closest verified match for “Better Hyper Island”. It extends
  the native HyperOS 3/4 island through LSPosed.
- [HyperCeiler 2.11.170](https://github.com/ReChronoRain/HyperCeiler/releases/tag/2.11.170)
  is the latest stable version checked and excludes HyperOS 4. The
  [official Canary channel](https://t.me/s/cemiuiler_canary) has
  experimental OS4 fixes, including changes for the Rust launcher.
- [HyperLight 1.2.4](https://github.com/Xposed-Modules-Repo/com.kiminonawa.HyperLight/releases/tag/124-1.2.4(API-102)-LiquidGlass)
  is the HyperOS 4 branch with Xposed API 102. Test shared SystemUI,
  plugin and launcher scopes independently of the Mods Center replacements.
- [Fingerprint Cataloge v1.3.0](https://github.com/custombeta/fingerprint-cataloge/releases/tag/v1.3.0)
  adds fingerprint icons and animations through LSPosed API 101 or newer.
  Its author permits credited sharing for personal non-commercial use.
  Confirm that lockscreen and AOD animations coexist with the r8s optical
  illumination path before enabling it.
