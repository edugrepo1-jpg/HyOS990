#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage only the pinned Android app payloads supplied by Mods Center."""

import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
from zipfile import ZipFile

CONTROL_CENTER = (
    "iOS27_plugin_mod_v1.1@kashis_cringey_stuffs.zip",
    "fea06c0359aff262e92ff363f3340aff3a13f11733ad0de624bf297153c4f5b9",
    89433471, "iOS-Control-Center-HyperOS/1.1-5",
    {"files/OS4/MIUISystemUIPlugin.apk": "app/MIUISystemUIPlugin/MIUISystemUIPlugin.apk"},
)

MODS = (
    (
        "HyperOS4_RustLauncherMod_v1.4.zip",
        "07bbcd31bac3f382709c239c786fab713106be6e9a6bb54dee9be05ef4bc0129",
        89432875, "HyperOS-Rust-Launcher-Mod/1.4",
        {
            "files/MiuiHome.apk": "priv-app/MiuiHome/MiuiHome.apk",
            "system/product/etc/permissions/privapp-permissions-com.miui.home-mod.xml":
                "etc/permissions/privapp-permissions-hyos-r8s-kashi-home.xml",
        },
    ),
    (
        "HyperOS4_AOD_v4.0@kashis_cringey_stuffs.zip",
        "88ba8014920b79f717b2fcffe4f9979f05904184cdcdb81a753ecd52b6267d44",
        89433303, "HyperOS-AOD/4.0-43",
        {
            "files/MIUIAod.apk": "priv-app/MIUIAod/MIUIAod.apk",
            "system/product/etc/permissions/privapp_whitelist_com.miui.aod.xml":
                "etc/permissions/privapp-permissions-hyos-r8s-kashi-aod.xml",
        },
    ),
    (
        "HyperOS_ScreenshotV1.1@kashis_cringey_stuffs.zip",
        "da77d8473657d9ccd827f1bf2f5dfd3b3cbaed3557bf6829a9fe62016cd06fbe",
        89433226, "HyperOS-Screenshot-mod/1.1",
        {"files/MIUIScreenshot.apk": "app/MIUIScreenshot/MIUIScreenshot.apk"},
    ),
)


def verify_archive(archive, digest):
    with archive.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest()
    if actual != digest:
        raise ValueError(f"{archive.name}: SHA-256 mismatch")


def obtain_archive(work, name, digest, project, release):
    if archive_dir := os.environ.get("HYOS_R8S_MOD_ARCHIVES"):
        archive = Path(archive_dir) / name
    else:
        archive = work / name
        base = f"https://gitlab.com/api/v4/projects/{project}/packages/generic"
        subprocess.run(
            ["curl", "--fail", "--silent", "--show-error", "--location", "--proto", "=https",
             "--proto-redir", "=https", "--retry", "3", "--output", str(archive),
             f"{base}/{release}/{name.replace('@', '%40')}"],
            check=True,
        )
    verify_archive(archive, digest)
    return archive


def stage(product, work, output, mods=MODS):
    for name, digest, project, release, entries in mods:
        for filename in entries.values():
            if filename.endswith(".apk") and not (product / filename).is_file():
                raise ValueError(f"expected stock HyperOS 4 application at product/{filename}")
        archive = obtain_archive(work, name, digest, project, release)
        with ZipFile(archive) as zipped:
            for member, filename in entries.items():
                target = output / "product" / filename
                target.parent.mkdir(parents=True, exist_ok=True)
                with zipped.open(member) as source, target.open("wb") as destination:
                    shutil.copyfileobj(source, destination)
        print(f"Pinned and staged {name}")


def stage_extension(work, output):
    name, digest, project, release, _ = MODS[0]
    archive = obtain_archive(work, name, digest, project, release)
    target = output / "product/data-app/HyperLauncherExt/HyperLauncherExt.apk"
    target.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(archive) as zipped:
        with zipped.open("files/HyperLauncherExt.apk") as source, target.open("wb") as destination:
            shutil.copyfileobj(source, destination)
    subprocess.run(["apksigner", "verify", str(target)], check=True)


if __name__ == "__main__":
    if sys.argv[1] == "extension":
        stage_extension(*(Path(arg) for arg in sys.argv[2:]))
    elif sys.argv[1] == "control":
        stage(*(Path(arg) for arg in sys.argv[2:]), mods=(CONTROL_CENTER,))
    else:
        stage(*(Path(arg) for arg in sys.argv[1:]))
