# Artisan One UI 8.5 camera on HyOS990 r8s

The donor is the SamsungCamera APK for the r8s in the
[ArtisanROM tree](https://github.com/edugrepo1-jpg/ArtisanROM/tree/730bce280bc5c625316e3b646754947f2636074c/target/r8s).
The tracked APK has SHA-256
`93b5e1a18f29e5d105704fe0f7cf8bdcd8da822a095aa6a60eb6dbe66bb5b818`.
It is an Android 16 APK with four DEX files and 18 bundled ARM64 libraries.
The r8s Artisan build
[42678955224](https://github.com/edugrepo1-jpg/ArtisanROM/actions/runs/42678955224)
assembled the full ROM from Samsung donor firmware `S926BXXSHDZI1`
and r8s stock firmware `G780FXXSOFYJ1`. Its downloadable archive has expired.
The r8s Lineage vendor in HyOS990 already exposes Samsung camera IDs 0, 1,
2, 3 and 50 and declares the Samsung AIDL camera provider.

## Modes to qualify

| Area | Declared capabilities in the r8s Artisan source |
| --- | --- |
| Basic capture | Photo, Video, Portrait and Portrait Video. Main, ultra-wide, telephoto and front cameras. Rear stills up to 4032 × 3024 and high-resolution front stills up to 6528 × 4896. |
| Additional modes | Pro Photo, Pro Video, Single Take, Night, Food, Panorama, Super Slow Motion, Slow Motion, Hyperlapse, Dual Recording and QR scanner. |
| Formats and processing | HEIF, Auto HDR, Portrait HDR, Motion Photo at 30 fps, high-speed video, Super Steady, video stabilization with tracking autofocus, custom filters, beauty and scene detection. |
| Pro tools | Auto-exposure priority, histogram, focus peaking, audio input selection, Bluetooth microphone mixing and zoom rocker. |
| Documents | Document scan, manual crop and text extraction. |

Artisan's [camera compatibility patch](https://github.com/edugrepo1-jpg/ArtisanROM/commit/b533c22be69282dd7e791656225a26e215197370)
records photo and video tests on the SM-G780F. The
[front slow-motion patch](https://github.com/edugrepo1-jpg/ArtisanROM/commit/b5a6e07878dc145850598b059ce94906f677ce77)
records a 1080p capture at 120 fps in Artisan. Each mode still needs to be
tested under HyperOS.

## Framework and native checks

Run the preflight on the decoded manifest and assembled partition trees.

```bash
apktool d --only-manifest -o /path/to/camera-manifest /path/to/SamsungCamera.apk
python3 devices/r8s/camera/check_dependencies.py \
    /path/to/camera-manifest/AndroidManifest.xml /path/to/port/fs
```

The HyperOS staging tree lacks the registered Java libraries
`semextendedformat` and `secimaging` and these public ARM64 libraries.

- `libMyFilterPlugin.camera.samsung.so`
- `libagifencoder.quram.so`
- `libexifa.camera.samsung.so`
- `libjpega.camera.samsung.so`
- `libsecimaging.camera.samsung.so`
- `libsecimaging_pdk.camera.samsung.so`

The existing Lineage vendor provides `libOpenCL.so` through a symlink
to its Mali library. The preflight checks only declared required Java
and native ARM64 libraries. Samsung framework API calls, camera HAL
vendor tags, optional processing libraries, companion services and each
library's ELF dependencies require further verification.

The tracked APK places `Resolution`, `CapabilityProvider` and
`CustomMultiCameraIdController` in `classes3.dex`. The Artisan runtime
patch targets those classes in `classes4.dex`, and its default-value
edits include hunks that do not apply cleanly to the tracked APK.
Compare with the camera extracted from the firmware used by the successful
Artisan build before adapting those changes. The Food detector is pulled from
the r8s stock firmware by that build. Donor ODEX and VDEX depend on the
donor boot classpath.

Qualify app startup, preview, capture and playback on all four physical
lenses before making the Samsung camera the default. Test video with
audio next, then run through the mode table and verify saved output.

## Firmware extraction results

ServerHive extracted the two original firmware versions used by the
Artisan CI run. The Samsung Galaxy S24+ archive supplied both framework
JARs with intact `classes.dex`, their registration XMLs, and all six
required ARM64 libraries. Staging these files with the corresponding
Samsung and Quram public library entries passed the manifest preflight.
The Galaxy S20 FE stock archive supplied the matching ARM64 Food
detector.

The stock Android 16 camera APK has SHA-256
`3a4ca45340b683dfddf3af8a524b2f487461ba264c199254e1bc1bc2c1883fdf`.
The r8s ARM64 Food detector has SHA-256
`bd312ed988a165a4f4c0464b1207ea4da5ab58d0aba34069079db08a2fc667df`.

The manifest check is insufficient for runtime. ELF inspection found
additional imaging dependencies, including
`libsecjpeginterface.camera.samsung.so`, `libsccore.so` and
`libsimba.media.samsung.so`. The transitive
`libimagecodec.media.quram.so` and
`libsimba.heifdec.media.samsung.so` are exported by the S24+'s
`com.samsung.android.media.imagecodec.system` APEX. Both ARM64
libraries were found in the extracted APEX payload. Verify their
namespace and symbol compatibility with HyperOS before integrating
them. The app also references
Samsung-specific runtime types including `SemFloatingFeature`,
`SemDvfsManager` and the camera service worker.
The three r8s camera runtime patches still require Artisan's prior
build transformations when applied to a fresh stock APK.
