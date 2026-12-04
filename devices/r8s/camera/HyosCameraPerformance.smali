.class public final Lcom/sec/android/app/camera/HyosCameraPerformance;
.super Ljava/lang/Object;

.field private static final INSTANCE:Lcom/sec/android/app/camera/HyosCameraPerformance;

.method static constructor <clinit>()V
    .locals 1

    new-instance v0, Lcom/sec/android/app/camera/HyosCameraPerformance;
    invoke-direct {v0}, Lcom/sec/android/app/camera/HyosCameraPerformance;-><init>()V
    sput-object v0, Lcom/sec/android/app/camera/HyosCameraPerformance;->INSTANCE:Lcom/sec/android/app/camera/HyosCameraPerformance;
    return-void
.end method

.method private constructor <init>()V
    .locals 0

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V
    return-void
.end method

.method public static createInstance(Landroid/content/Context;Ljava/lang/String;)Lcom/sec/android/app/camera/HyosCameraPerformance;
    .locals 1

    sget-object v0, Lcom/sec/android/app/camera/HyosCameraPerformance;->INSTANCE:Lcom/sec/android/app/camera/HyosCameraPerformance;
    return-object v0
.end method

.method public checkHintSupported(I)Z
    .locals 1

    const/4 v0, 0x0
    return v0
.end method

.method public setHint(I)V
    .locals 0

    return-void
.end method

.method public acquire()V
    .locals 0

    return-void
.end method

.method public acquire(I)V
    .locals 0

    return-void
.end method

.method public release()V
    .locals 0

    return-void
.end method
