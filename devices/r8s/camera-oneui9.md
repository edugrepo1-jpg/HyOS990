# Samsung Camera from the One UI 9 r8s port

Source revision [808293c](https://github.com/edugrepo1-jpg/UN1CA_y2slte/tree/808293cf98ee918356cbe0a0551d3e779735cd1a).
The [r8s feature XML](https://github.com/edugrepo1-jpg/UN1CA_y2slte/blob/808293cf98ee918356cbe0a0551d3e779735cd1a/target/r8s/camera/camera-feature.xml)
has 182 local declarations. The table records the declared capabilities for integration testing.

| Area | Declared in the source |
| --- | --- |
| Shooting modes | Photo, Video, Portrait, Pro, Pro Video, Single Take, Night, Food, Panorama, Super Slow Motion, Slow Motion, Hyperlapse, Portrait Video, Dual Recording and QR scanning. Pro Photo, Food, Panorama, Super Slow Motion and QR use the rear camera. The other modes include front-camera variants. |
| Photo formats | The main rear camera defaults to 4032 × 3024. The front defaults to 3648 × 2736 and declares a 6528 × 4896 high-resolution output. Photo ratios include 4:3, 16:9, 1:1 and full screen. The Pro Video maps include a 21:9 crop. HEIF, Auto HDR, Motion Photo at 30 fps, Quick Take and high-resolution capture interval are declared. |
| Video formats | Rear and front maps include UHD at 30 and 60 fps, FHD at 30, 60 and 120 fps, 2400 × 1080, 1440 × 1440 and HD. The rear additionally declares UHD and FHD 24 fps and cropped 3840 × 1644 and 1920 × 824 modes. The 176 × 144 legacy profile appears on both. |
| Recording controls | Auto FPS, high bitrate, in-recording front/rear switch, saved mirror orientation, snapshots during recording where supported, dual recording, Super Steady, VDIS with tracking autofocus, and front and rear auto framing at FHD. |
| Pro and Pro Video | Auto-exposure priority, rear ultrawide, histogram, expanded shutter-speed range, focus peaking, audio input selection, Bluetooth mic mixing and a zoom rocker. |
| Portrait, effects and processing | Large, single and dual bokeh, wide/main dual portrait, portrait HDR, portrait scene detection, torch, portrait video beauty, selfie tone, face brightness, body beauty, custom filters, night beauty, rear video beauty and post-capture processing. |
| Scene and document tools | Intelligent scene tips, additional scene effects, composition guide, document scan, manual document crop and text extraction. |
| Dedicated modes | Single Take with extended capture, continuous focus, filters, highlights, stabilization and dynamic slow motion. Night mode has front angle, rear lens selection and zoom. Food has seamless zoom. Super Slow Motion has motion detection. Hyperlapse has rear and front night modes, Super Steady and astrophotography. |
| Lenses and UI | Main, ultrawide (CameraService ID 2), telephoto (ID 50, 3×), and front. Seamless zoom, sensor crop, zoom map, dynamic front field of view, wide-lens correction, wide-lens flash, paused preview, quick preview, shortcut launch, tap and hold shutter, thermal torch warning and Camera Assistant integration. |

The current HyOS vendor reports public camera IDs 0, 1, 2, 3 and 50 and declares the Samsung camera provider in VINTF. The ultrawide and telephoto IDs agree with the donor XML. Verify the physical stream mapping as well as the app-facing Camera2 characteristics before enabling each mode.

## Integration entry point

Use the Android 17 SamsungCamera APK selected by the One UI 9 build from
SM-S926B firmware `S926BXXSIEZJ1`. GitHub Actions build
[41532197894](https://github.com/edugrepo1-jpg/UN1CA_y2slte/actions/runs/41532197894)
succeeded and exposes no downloadable artifact. Pin the exact built APK hash
once the donor APK has been extracted. Its
[r8s runtime patch](https://github.com/edugrepo1-jpg/UN1CA_y2slte/blob/808293cf98ee918356cbe0a0551d3e779735cd1a/unica/patches/camera/r8s_runtime.sh)
changes resolution enums in that APK and loads the Food detector into its native namespace.
The separate modes patch normalizes capture shortcuts. The HDR patch selects the matching
ArcSoft LLHDR/MFHDR nodes. The donor also uses Samsung framework APIs, native camera libraries,
privileged permissions, camera metadata and companion services such as Motion Photo and Single Take.
Inventory these dependencies from the same APK and successful One UI 9 build before producing
the device module. Keep the existing camera provider and test the Samsung camera as a separate
entry point until the preview, still and video paths work for each exposed lens.

The split `e2sxxx` APK in the repository reassembles with valid ZIP
integrity. Its manifest reports Samsung Camera 16.0.00.66, compiled
for SDK 36, and requires the `semextendedformat` and `secimaging`
libraries. The One UI 9 runtime patch requires the Android 17 donor.

The nine source tests at the pinned revision passed locally. They exercise
resolution enums, rejection of unknown modes and changed APK structures, and
the HDR node mapping.

Device qualification starts with camera launch, preview, still capture, playback, video audio and
lens switching. Use the table above for the second pass, with separate output validation for
video frame rate, stabilization, focus, HDR and depth effects.
