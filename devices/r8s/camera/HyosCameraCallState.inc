.method private getAudioContext()Landroid/content/Context;
    .locals 1

    iget-object v0, p0, Lcom/sec/android/app/camera/provider/CallStateManager;->mCameraContext:Lcom/sec/android/app/camera/interfaces/CameraContext;
    invoke-interface {v0}, Lcom/sec/android/app/camera/interfaces/ActivityContext;->getApplicationContext()Landroid/content/Context;
    move-result-object v0
    return-object v0
.end method

.method public onModeChanged(I)V
    .locals 3

    iget-object v0, p0, Lcom/sec/android/app/camera/provider/CallStateManager;->mHyosAudioManager:Landroid/media/AudioManager;
    if-eqz v0, :done

    iget-object v0, p0, Lcom/sec/android/app/camera/provider/CallStateManager;->mCameraContext:Lcom/sec/android/app/camera/interfaces/CameraContext;
    invoke-interface {v0}, Lcom/sec/android/app/camera/interfaces/ActivityContext;->isRunning()Z
    move-result v0
    if-eqz v0, :done

    # Reuse the app's in-call handler for both carrier and communication audio.
    const/4 v0, 0x2
    if-ne p1, v0, :handle_mode
    const/4 p1, 0x3

    :handle_mode
    invoke-direct {p0}, Lcom/sec/android/app/camera/provider/CallStateManager;->getAudioContext()Landroid/content/Context;
    move-result-object v0

    new-instance v1, Landroid/content/Intent;
    invoke-direct {v1}, Landroid/content/Intent;-><init>()V
    const-string v2, "android.samsung.media.extra.AUDIO_MODE"
    invoke-virtual {v1, v2, p1}, Landroid/content/Intent;->putExtra(Ljava/lang/String;I)Landroid/content/Intent;
    invoke-direct {p0, v0, v1}, Lcom/sec/android/app/camera/provider/CallStateManager;->onAudioModeChanged(Landroid/content/Context;Landroid/content/Intent;)V

    :done
    return-void
.end method
