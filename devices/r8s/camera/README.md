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

The tracked APK is version 16.0.00.58 and puts the main camera
classes in `classes3.dex`. The successful Artisan build uses firmware
APK 16.5.02.36. Its classes match the r8s runtime patch in
`classes4.dex` when decoded with Apktool's `--no-debug-info` option.
The Food detector comes from the r8s stock firmware.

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
All three r8s patches applied exactly to 16.5.02.36 with the same
Apktool disassembly option as Artisan CI.

## Standalone r8s test APK

Prepare the APK on ServerHive using the extracted firmware trees and
the ARM64 directory of the Samsung imagecodec APEX payload.

```bash
bash devices/r8s/camera/prepare_artisan_probe.sh \
    /path/to/S926BXXSHDZI1/system/system \
    /path/to/G780FXXSOFYJ1/system/system \
    /path/to/imagecodec-payload/lib64 \
    /path/to/server/output
```

This target builds an app with the original Samsung camera package name
and keeps Xiaomi Camera as a separate installed application. It uses the
project test environment's signing key. It is outside the normal ROM build
until the preview, photo and video tests pass on the r8s.

The camera feature XML is loaded from app-private storage. The storage
adapter uses the current Android storage manager for SD and USB volumes.
The camera's Samsung feature readers use the r8s camera settings, and
the region calls use the device locale. The version bridge reads the
device's original Android API level and uses the r8s stock One UI 5.1
value internally when the donor camera requires a known feature enum.
The app uses the APK's Android user for post-processing paths and
Android's Wi-Fi display status API. The standalone APK uses Android's
audio-mode listener for call transitions without adding phone permissions.
It keeps the HyperOS display profile and Android window sizing. Samsung
microphone zoom is unavailable because HyperOS does not implement its
audio-service command. The standalone APK leaves performance hints to the
HyperOS power HAL. It also disables the Samsung voice shutter until its
speech engine is available. The preview bridge uses Android Camera2
for the dimensions and output configuration. It uses Camera2's default
stream use case for the standalone APK.

On the r8s, the test APK drew the UI and opened camera ID 0. Camera2
then reached session configuration, but the r8s vendor camera process
restarted before a preview frame, both with the donor's stream hints and
with the default use case. The full Artisan output set has yet to be
qualified against the r8s vendor. Use the ColorOS lens map and normal
Camera2 output sets as the hardware baseline. Photo, video and lens
switching are still unverified.

Native codec loading and Samsung framework calls still need on-device
qualification. Confirm the activity stays open in logcat and that
CameraService shows a live session before testing captures.

## Physical lenses and the ColorOS reference

ColorOS r8s validated the main sensor at ID 0, front at ID 1, ultra-wide
at ID 2, and 3x telephoto at ID 50. Its port registers ID 50 after
reading rear-facing Camera2 characteristics and confirming JPEG
output sizes. It keeps the lens selector available after switching
to telephoto and qualifies each lens separately for Photo, Video, Pro
and Night. The same r8s running HyOS reports focal lengths of 5.4 mm
(main), 3.72 mm (front), 1.74 mm (ultra-wide) and 7.12 mm (telephoto).
See the [ColorOS lens fix](https://github.com/At30c/ColorOS17-Exynos990/commit/3a1756de08dc452c8d55a32767b3924948f290a4).

Under HyOS, the Artisan preview initially requested `BACK_SEAMLESS_ZOOM`
at ID 20, which is absent from CameraService. The test APK disables
that logical zoom capability in the app-local feature XML. The
physical ultra-wide and telephoto IDs stay at 2 and 50. Lens selection,
visibility of the zoom controls after each switch and saved capture
quality still need validation on this ROM.
