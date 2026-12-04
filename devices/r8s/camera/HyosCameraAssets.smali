.class public final Lcom/sec/android/app/camera/HyosCameraAssets;
.super Ljava/lang/Object;

.field private static cameraDirectory:Ljava/lang/String;

.method public static install(Landroid/content/Context;)V
    .locals 3

    invoke-virtual {p0}, Landroid/content/Context;->getFilesDir()Ljava/io/File;

    move-result-object v0

    new-instance v1, Ljava/io/File;

    const-string v2, "hyos-camera-features"

    invoke-direct {v1, v0, v2}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    invoke-virtual {v1}, Ljava/io/File;->mkdirs()Z

    invoke-virtual {v1}, Ljava/io/File;->isDirectory()Z

    move-result v2

    if-nez v2, :copy_feature

    new-instance v0, Ljava/io/IOException;

    const-string v1, "Cannot create the app-local camera feature directory"

    invoke-direct {v0, v1}, Ljava/io/IOException;-><init>(Ljava/lang/String;)V

    throw v0

    :copy_feature
    const-string v0, "hyos-r8s-camera-feature.xml"

    const-string v2, "camera-feature.xml"

    invoke-static {p0, v1, v0, v2}, Lcom/sec/android/app/camera/HyosCameraAssets;->copyAsset(Landroid/content/Context;Ljava/io/File;Ljava/lang/String;Ljava/lang/String;)V

    const-string v0, "hyos-r8s-floating-feature.xml"

    const-string v2, "floating_feature.xml"

    invoke-static {p0, v1, v0, v2}, Lcom/sec/android/app/camera/HyosCameraAssets;->copyAsset(Landroid/content/Context;Ljava/io/File;Ljava/lang/String;Ljava/lang/String;)V

    invoke-virtual {v1}, Ljava/io/File;->getAbsolutePath()Ljava/lang/String;

    move-result-object v0

    const-string v1, "/"

    invoke-virtual {v0, v1}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    sput-object v0, Lcom/sec/android/app/camera/HyosCameraAssets;->cameraDirectory:Ljava/lang/String;

    return-void

.end method

.method private static copyAsset(Landroid/content/Context;Ljava/io/File;Ljava/lang/String;Ljava/lang/String;)V
    .locals 6

    new-instance v0, Ljava/io/File;

    invoke-direct {v0, p1, p3}, Ljava/io/File;-><init>(Ljava/io/File;Ljava/lang/String;)V

    invoke-virtual {v0}, Ljava/io/File;->toPath()Ljava/nio/file/Path;

    move-result-object v0

    invoke-virtual {p0}, Landroid/content/Context;->getAssets()Landroid/content/res/AssetManager;

    move-result-object v1

    invoke-virtual {v1, p2}, Landroid/content/res/AssetManager;->open(Ljava/lang/String;)Ljava/io/InputStream;

    move-result-object v2

    :try_start_copy
    const/4 v3, 0x1

    new-array v3, v3, [Ljava/nio/file/CopyOption;

    const/4 v4, 0x0

    sget-object v5, Ljava/nio/file/StandardCopyOption;->REPLACE_EXISTING:Ljava/nio/file/StandardCopyOption;

    aput-object v5, v3, v4

    invoke-static {v2, v0, v3}, Ljava/nio/file/Files;->copy(Ljava/io/InputStream;Ljava/nio/file/Path;[Ljava/nio/file/CopyOption;)J
    :try_end_copy
    .catchall {:try_start_copy .. :try_end_copy} :close_on_error

    invoke-virtual {v2}, Ljava/io/InputStream;->close()V

    return-void

    :close_on_error
    move-exception v0

    invoke-virtual {v2}, Ljava/io/InputStream;->close()V

    throw v0
.end method

.method public static directory()Ljava/lang/String;
    .locals 1

    sget-object v0, Lcom/sec/android/app/camera/HyosCameraAssets;->cameraDirectory:Ljava/lang/String;

    return-object v0
.end method

.method public static floatingFeatures()Ljava/lang/String;
    .locals 2

    invoke-static {}, Lcom/sec/android/app/camera/HyosCameraAssets;->directory()Ljava/lang/String;

    move-result-object v0

    const-string v1, "floating_feature.xml"

    invoke-virtual {v0, v1}, Ljava/lang/String;->concat(Ljava/lang/String;)Ljava/lang/String;

    move-result-object v0

    return-object v0
.end method
