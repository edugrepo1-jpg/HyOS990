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
| [Rust Launcher v1.4](https://gitlab.com/mods-center/HyperOS-Rust-Launcher-Mod/-/releases/v1.4) | MiuiHome 8.01.02.9258 ARM64 and its separately signed HyperLauncherExt 3.9 app. Enabled for the r8s. | Home and Recents worked. Switching the Dock setting and restarting Home changed the rendered dock. |
| [iOS27 control center v1.1](https://gitlab.com/mods-center/iOS-Control-Center-HyperOS/-/releases/v1.1) | The HyperOS 4 plugin matches the donor version 18.3.2.57.0. Enabled for the r8s. | The redesigned panel rendered with the exact test APK mapped by SystemUI. |
| [Screenshot v1.1](https://gitlab.com/mods-center/HyperOS-Screenshot-mod/-/releases/v1.1) | Editor 1.6.3.40, selected for the next clean r8s validation build. | Test capture, editing, sharing and saving. An existing 1.6.3.47 update took precedence in the device test. |

The r8s modules stage exact APK paths from these three archives
by SHA-256. The build tool signs the replacement system APKs
using the project key and keeps the original certificate for the
companion. HyperLauncherExt is installed as a privileged product app
so it can write the launcher's native settings and restart Home.
Its privapp allowlist grants launcher restart and denies log, cache
and app-switch permissions. Each system APK has a separate build module.
`HYOS_R8S_MOD_ARCHIVES` optionally points to a directory containing the
supplied ZIPs. The pinned author releases are the default input source.
The r8s build enables Launcher, its companion, Control Center, and
Screenshot. Launcher and Control Center passed temporary mount tests.
Screenshot still needs functional qualification on a fresh install.

### Legacy Launcher V7

The supplied `HyperOS_LauncherV7@kashis_cringey_stuffs.zip` contains
MiuiHome 7.50.06.2534, a DEX launcher using the same package as Rust
MiuiHome 8.01.02.9258. Its original v3 APK signature failed the integrity
check. A separately signed APK was accepted on the SM-G780F with
Vector and Zygisk disabled for the trial. Android then failed to load
`com.miui.home.MainApplication` when starting Home. The class was
present in the signed APK's DEX. The trial retained the r8s framework
overlay and did not install XiaomiEUExt, whose optional integration
is for app hiding and search. Keep the verified Rust Launcher as the
r8s build default. The V7 author describes the legacy release and
the separate Rust branch in the
[Mods Center launcher repository](https://github.com/Mods-Center/HyperOS-Launcher/releases).

### Dock sizing

On the r8s owner profile, unset Dock preferences default to a horizontal
margin of `54 dp` and a height adjustment of `−16 dp`. The ROM also
enables the Dock when the activation preference is unset. The first-boot
task respects all explicit settings, including zero height adjustment or
a disabled Dock. Existing user choices continue to take precedence.

In **HyperLauncherExt → Dock**, enable the Dock. In **Fundo do dock**,
increase **Margem horizontal** to narrow the left and right sides, or
decrease it to widen them. Adjust **Altura** to shrink or expand the
background vertically. **Deslocamento dos ícones** moves the icon row
so it can be centered after changing the height. Restart Home to
apply. The current launcher adjusts the sides in pairs. It does not
provide four independent edge controls.

### SM-G780F hardware qualification

- **Rust Launcher:** A single-file bind let Package Manager scan
  8.01.02.9258 while the HyperOS spawner still loaded native code from
  the stock inode. Binding the full MiuiHome directory made the running
  launcher map the signed candidate APK and load `libkashidock.so`.
  Changing `kashi_dock_enable` updated the helper immediately. The
  visual change appeared after restarting Home, confirmed with an
  on-device comparison. Home worked with the new library. Further
  widget, gesture and companion checks belong to full-image testing.
- **Control Center:** The initial bind was visible to Package Manager,
  but SystemUI still mapped the stock inode and showed the stock
  panel. A temporary bind in the application launcher namespace gave
  SystemUI the signed test APK on restart, with a matching SHA-256 and
  mapped inode. The redesigned panel rendered on the lock screen, with
  redesigned connectivity controls, tiles and vertical sliders. The
  media slider changed the volume from 15 to 7 and the test restored it
  to 15. The island center still resolved to 60 px. The build installs
  the APK in the product image and discards the donor OAT files. Tile editing,
  unlocked notification interactions and the result from a complete
  build still need testing.
- **Screenshot:** The mounted replacement matched the signed test APK.
  Package Manager expressly rejected 1.6.3.40 in favor of the existing
  1.6.3.47 update under `/data/app`. The installed update was preserved.
  The product image includes the editor for the next clean-build test.
  It relies on Android's normal precedence for existing updates.

## Additional modules

The official HyperIsland, HyperLight and Fingerprint Cataloge APKs
passed SHA-256 and signature checks and installed on the r8s.
NeoZygisk 2.4 and Vector 2.2 booted on the r8s and the Vector daemon
reported API 102. Test scopes and results:

- HyperIsland loaded into SystemUI. The HyperOS notification settings
  code logged `Bad user -1` with the module enabled and disabled.
  The build module for the original APK is disabled because the
  extension depends on LSPosed.
- Fingerprint Cataloge loaded into SystemUI. The maintainer applied
  a visual change and verified fingerprint illumination and unlock.
  The build module for the original APK is disabled because the
  customization depends on an LSPosed-compatible API 101+ runtime.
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
  Its [license](https://github.com/custombeta/fingerprint-cataloge/blob/main/LICENSE.md)
  permits credited sharing for personal, non-commercial use.

## App rollback for r8s validation

From a workstation with ADB and Android SDK build tools:

```sh
bash devices/r8s/tools/app-rollback.sh status
bash devices/r8s/tools/app-rollback.sh upgrade com.example.app ./base.apk
bash devices/r8s/tools/app-rollback.sh rollback com.example.app
```

The upgrade command accepts split APKs after the base APK. It verifies
that the target is an r8s, the package is already installed, and the
input APKs identify that same package and pass signature verification.
Android validates the update and creates the rollback record for an
eligible update. The rollback may restore the app's data snapshot,
including replacing changes made after the update.
