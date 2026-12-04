.method private hyosRegisterPrimaryLens(I)V
    .locals 5

    # The r8s CameraService reports ID 0 as back and ID 1 as front.
    # Preserve a vendor role when available. Otherwise verify the standard
    # Camera2 facing metadata before registering the corresponding primary ID.
    iget-object v0, p0, Lx6/d;->h:Landroid/util/SparseIntArray;

    const/4 v1, -0x1

    invoke-virtual {v0, p1, v1}, Landroid/util/SparseIntArray;->get(II)I

    move-result v2

    if-ne v2, v1, :hyos_done

    iget-object v1, p0, Lx6/b;->d:Landroid/util/SparseArray;

    invoke-virtual {v1, p1}, Landroid/util/SparseArray;->get(I)Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Landroid/hardware/camera2/CameraCharacteristics;

    if-eqz v1, :hyos_done

    sget-object v2, Landroid/hardware/camera2/CameraCharacteristics;->LENS_FACING:Landroid/hardware/camera2/CameraCharacteristics$Key;

    invoke-virtual {v1, v2}, Landroid/hardware/camera2/CameraCharacteristics;->get(Landroid/hardware/camera2/CameraCharacteristics$Key;)Ljava/lang/Object;

    move-result-object v1

    check-cast v1, Ljava/lang/Integer;

    if-eqz v1, :hyos_done

    invoke-virtual {v1}, Ljava/lang/Integer;->intValue()I

    move-result v2

    xor-int/lit8 v3, p1, 0x1

    if-ne v2, v3, :hyos_done

    invoke-virtual {v0, p1, p1}, Landroid/util/SparseIntArray;->put(II)V

    iget-object v0, p0, Lx6/d;->i:Ljava/util/ArrayList;

    invoke-static {p1}, Ljava/lang/Integer;->toString(I)Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v0, v4}, Ljava/util/ArrayList;->contains(Ljava/lang/Object;)Z

    move-result v1

    if-nez v1, :hyos_done

    invoke-virtual {v0, v4}, Ljava/util/ArrayList;->add(Ljava/lang/Object;)Z

    :hyos_done
    return-void
.end method
