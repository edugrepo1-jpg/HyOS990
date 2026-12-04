.class public final Lcom/sec/android/app/camera/HyosCameraStorage;
.super Ljava/lang/Object;

.field private static manager:Landroid/os/storage/StorageManager;

.method public static install(Landroid/content/Context;)V
    .locals 1

    const-class v0, Landroid/os/storage/StorageManager;

    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Landroid/os/storage/StorageManager;

    sput-object v0, Lcom/sec/android/app/camera/HyosCameraStorage;->manager:Landroid/os/storage/StorageManager;

    return-void
.end method

.method public static subsystem(Landroid/os/storage/StorageVolume;)Ljava/lang/String;
    .locals 2

    invoke-virtual {p0}, Landroid/os/storage/StorageVolume;->isRemovable()Z

    move-result v0

    if-eqz v0, :unknown

    invoke-virtual {p0}, Landroid/os/storage/StorageVolume;->getUuid()Ljava/lang/String;

    move-result-object v0

    sget-object v1, Lcom/sec/android/app/camera/HyosCameraStorage;->manager:Landroid/os/storage/StorageManager;

    if-eqz v0, :unknown

    if-eqz v1, :unknown

    :try_start
    invoke-virtual {v1, v0}, Landroid/os/storage/StorageManager;->findVolumeByUuid(Ljava/lang/String;)Landroid/os/storage/VolumeInfo;

    move-result-object v0

    if-eqz v0, :unknown

    invoke-virtual {v0}, Landroid/os/storage/VolumeInfo;->getDisk()Landroid/os/storage/DiskInfo;

    move-result-object v0

    if-eqz v0, :unknown

    invoke-virtual {v0}, Landroid/os/storage/DiskInfo;->isSd()Z

    move-result v1

    if-eqz v1, :usb

    const-string v0, "sd"

    return-object v0

    :usb
    invoke-virtual {v0}, Landroid/os/storage/DiskInfo;->isUsb()Z

    move-result v1

    if-eqz v1, :unknown

    const-string v0, "usb"

    return-object v0
    :try_end
    .catch Ljava/lang/SecurityException; {:try_start .. :try_end} :unsupported
    .catch Ljava/lang/LinkageError; {:try_start .. :try_end} :unsupported

    :unsupported
    move-exception v0

    :unknown
    const-string v0, ""

    return-object v0
.end method

.method public static path(Landroid/os/storage/StorageVolume;)Ljava/lang/String;
    .locals 1

    invoke-virtual {p0}, Landroid/os/storage/StorageVolume;->getDirectory()Ljava/io/File;

    move-result-object v0

    if-eqz v0, :unavailable

    invoke-virtual {v0}, Ljava/io/File;->getAbsolutePath()Ljava/lang/String;

    move-result-object v0

    return-object v0

    :unavailable
    const/4 v0, 0x0

    return-object v0
.end method
