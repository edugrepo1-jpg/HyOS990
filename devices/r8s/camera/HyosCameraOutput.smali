.class public final Lcom/sec/android/app/camera/HyosCameraOutput;
.super Ljava/lang/Object;

.method public static create(ILandroid/view/Surface;II)Landroid/hardware/camera2/params/OutputConfiguration;
    .locals 1

    new-instance v0, Landroid/hardware/camera2/params/OutputConfiguration;
    invoke-direct {v0, p0, p1, p2}, Landroid/hardware/camera2/params/OutputConfiguration;-><init>(ILandroid/view/Surface;I)V
    invoke-static {v0, p3}, Lcom/sec/android/app/camera/HyosCameraOutput;->setVendorUseCase(Landroid/hardware/camera2/params/OutputConfiguration;I)V
    return-object v0
.end method

.method public static create(Landroid/util/Size;Ljava/lang/Class;I)Landroid/hardware/camera2/params/OutputConfiguration;
    .locals 1

    new-instance v0, Landroid/hardware/camera2/params/OutputConfiguration;
    invoke-direct {v0, p0, p1}, Landroid/hardware/camera2/params/OutputConfiguration;-><init>(Landroid/util/Size;Ljava/lang/Class;)V
    invoke-static {v0, p2}, Lcom/sec/android/app/camera/HyosCameraOutput;->setVendorUseCase(Landroid/hardware/camera2/params/OutputConfiguration;I)V
    return-object v0
.end method

.method private static setVendorUseCase(Landroid/hardware/camera2/params/OutputConfiguration;I)V
    .locals 3

    invoke-static {p1}, Ljava/lang/Integer;->toUnsignedLong(I)J
    move-result-wide v0
    const/16 v2, 0x10
    shl-long/2addr v0, v2
    invoke-virtual {p0, v0, v1}, Landroid/hardware/camera2/params/OutputConfiguration;->setStreamUseCase(J)V
    return-void
.end method
