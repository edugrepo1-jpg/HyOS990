# KernelSU Next Manager for the r8s

The unmodified, officially signed APK is version `v3.4.2-402-g4db69eac`
(version code `33757`, UAPI `6`). The corresponding source and build
instructions are in [the pinned upstream tree](https://github.com/KernelSU-Next/KernelSU-Next/tree/4db69eacf2c1993662997a6cdacd59c16ae9f56c).
The APK comes from the `manager` artifact of [upstream Build Manager CI](https://github.com/KernelSU-Next/KernelSU-Next/actions/runs/47019806467).
The included license applies to the Manager.

The r8s Linux 4.19 kernel uses the head of upstream's `legacy` branch,
`e5f5ec998de88b9fc43c62cff8f7ae12d3f4800a`, which reports
`v3.4.0-legacy (30401-6)`. The Manager uses the same UAPI and its
APK v2 signing certificate matches the kernel's trusted SHA-256
`79e590113c4c4c0c222978e413a5faa801666957b1212a328e46c00c69821bf7`.
The newer upstream `dev` kernel targets a separate line of integration.

HyperOS scans `/product/data-app` for removable preloads and installs them
into `/data/app`, where the legacy kernel searches for the Manager.
The build preserves the upstream APK signature. Root requests continue to
use KernelSU Next's normal user approval.
