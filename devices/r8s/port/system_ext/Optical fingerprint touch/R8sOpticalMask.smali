.class public final Lcom/android/systemui/biometrics/R8sOpticalMask;
.super Ljava/lang/Object;

.field private static available:Z

.method static constructor <clinit>()V
    .locals 3
    :load_start
    const-string v0, "/system_ext/priv-app/MiuiSystemUI/lib/arm64/libr8sopticalmask.so"
    invoke-static {v0}, Ljava/lang/System;->load(Ljava/lang/String;)V
    const/4 v0, 0x1
    sput-boolean v0, Lcom/android/systemui/biometrics/R8sOpticalMask;->available:Z
    :load_end
    .catch Ljava/lang/LinkageError; {:load_start .. :load_end} :load_failed
    return-void

    :load_failed
    move-exception v0
    const-string v1, "R8sOpticalMask"
    const-string v2, "Optical mask library unavailable"
    invoke-static {v1, v2, v0}, Landroid/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I
    return-void
.end method

.method public static hide()V
    .locals 1
    sget-boolean v0, Lcom/android/systemui/biometrics/R8sOpticalMask;->available:Z
    if-eqz v0, :done
    invoke-static {}, Lcom/android/systemui/biometrics/R8sOpticalMask;->hideNative()V

    :done
    return-void
.end method

.method private static native hideNative()V
.end method

.method private static native showNative(Landroid/view/Surface;IIII)V
.end method

.method public static show(Lcom/android/systemui/biometrics/UdfpsControllerOverlay;)V
    .locals 5
    sget-boolean v0, Lcom/android/systemui/biometrics/R8sOpticalMask;->available:Z
    if-eqz v0, :done
    if-eqz p0, :done
    iget-object v0, p0, Lcom/android/systemui/biometrics/UdfpsControllerOverlay;->overlayTouchView:Lcom/android/systemui/biometrics/ui/view/UdfpsTouchOverlay;
    if-eqz v0, :done
    invoke-virtual {v0}, Landroid/view/View;->getViewRootImpl()Landroid/view/ViewRootImpl;
    move-result-object v0
    if-eqz v0, :done
    iget-object v0, v0, Landroid/view/ViewRootImpl;->mSurface:Landroid/view/Surface;

    iget-object p0, p0, Lcom/android/systemui/biometrics/UdfpsControllerOverlay;->sensorBounds:Landroid/graphics/Rect;
    if-eqz p0, :done
    iget v1, p0, Landroid/graphics/Rect;->left:I
    iget v2, p0, Landroid/graphics/Rect;->top:I
    invoke-virtual {p0}, Landroid/graphics/Rect;->width()I
    move-result v3
    invoke-virtual {p0}, Landroid/graphics/Rect;->height()I
    move-result v4
    invoke-static {v0, v1, v2, v3, v4}, Lcom/android/systemui/biometrics/R8sOpticalMask;->showNative(Landroid/view/Surface;IIII)V

    :done
    return-void
.end method
