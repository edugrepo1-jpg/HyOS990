// SPDX-License-Identifier: GPL-3.0-or-later
// The r8s SLSI framebuffer Composer recognizes Z=255 and forwards its
// fingerprint-mask state to the panel driver. Only the SystemUI press layer
// receives that Z value. Android's logical layer order is untouched.
.text
.global r8s_panel_mask_hwc
r8s_panel_mask_hwc:
    // Build-specific OutputLayer::getLayerFE() virtual call.
    cmp w26, #2                       // Composer DEVICE layer
    b.ne normal
    ldr x8, [x20]
    ldur x8, [x8, #-24]
    ldr x9, [x20, x8]
    add x0, x20, x8
    ldr x9, [x9, #32]
    blr x9
    stp x0, xzr, [sp, #-16]!
    ldr x8, [x0]
    ldr x8, [x8]                      // LayerFE::getCompositionState()
    blr x8
    cbz x0, restore
    ldr w8, [x0, #4076]               // Snapshot's trusted owner UID
    cmp w8, #1000
    b.ne restore
    ldr w8, [x0, #12]                 // Built-in display's layer stack
    cbnz w8, restore

    ldr x0, [sp]
    ldr x8, [x0]
    ldr x8, [x8, #80]                 // LayerFE::getDebugName()
    blr x8
    adr x1, mask_prefix
    mov w2, #mask_prefix_end-mask_prefix
    bl match_prefix
    add sp, sp, #16
    cbnz w0, normal
    mov w1, #255
    b dispatch

restore:
    add sp, sp, #16
normal:
    orr w1, w25, w27                  // Original Composer Z
dispatch:
    mov x0, x21
    ldr x9, [x21]
    ldr x8, [x9, #144]
    blr x8                            // Original HWC2::Layer::setZOrder()
    b resume_geometry

mask_prefix:
    .ascii "r8s optical backlight marker#"
mask_prefix_end:
    .balign 4
