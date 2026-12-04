#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Send the r8s press layer to Samsung's framebuffer fingerprint path."""

import hashlib
import struct
import subprocess
import sys
import tempfile
from pathlib import Path


SOURCE_SHA256 = "43598f06ca2c3c96b9eb243e4acb177a5ee77c01794d1cbac92c3934ae32c40e"
GEOMETRY_CALL = 0x6238FC
RESUME_GEOMETRY = 0x623908
STRNCMP_PLT = 0xCD0400
MASK_HOOK = 0xCD3010
RX_LOAD = (1, 5, 0x37C000, 0x37C000, 0x37C000, 0x957010, 0x957010, 0x4000)
LOAD_FORMAT = "<IIQQQQQQ"
NEXT_LOAD = 0xCD4000


def main() -> None:
    source, out, toolchain = map(Path, sys.argv[1:])
    image = bytearray(source.read_bytes())
    if hashlib.sha256(image).hexdigest() != SOURCE_SHA256:
        raise SystemExit("The r8s SurfaceFlinger source does not match its verified ABI.")
    original = bytes.fromhex("284940f921031b2a00013fd6")
    if image[GEOMETRY_CALL:RESUME_GEOMETRY] != original:
        raise SystemExit("Could not identify the original Composer Z-order call.")

    with tempfile.TemporaryDirectory() as name:
        temp = Path(name)
        obj, elf, text = (temp / n for n in ("mask.o", "mask.elf", "mask.bin"))
        subprocess.run([
            toolchain / "aarch64-linux-android31-clang", "-c",
            Path(__file__).with_name("panel-mask-hwc.S"), "-o", obj,
        ], check=True)
        subprocess.run([
            toolchain / "ld.lld", f"-Ttext={MASK_HOOK:#x}", "-e", "r8s_panel_mask_hwc",
            f"--defsym=match_prefix={STRNCMP_PLT:#x}",
            f"--defsym=resume_geometry={RESUME_GEOMETRY:#x}",
            "-o", elf, obj,
        ], check=True)
        subprocess.run([toolchain / "llvm-objcopy", "-O", "binary", "--only-section=.text", elf, text],
                       check=True)
        code = text.read_bytes()

    end = MASK_HOOK + len(code)
    offset = struct.unpack_from("<Q", image, 32)[0]
    stride, count = struct.unpack_from("<HH", image, 54)
    programs = [offset + i * stride for i in range(count)]
    segments = [entry for entry in programs if struct.unpack_from(LOAD_FORMAT, image, entry) == RX_LOAD]
    if len(segments) != 1 or end > NEXT_LOAD or not code or any(image[MASK_HOOK:end]):
        raise SystemExit("No verified executable space for the r8s optical-mask hook.")
    length = end - RX_LOAD[2]
    struct.pack_into("<QQ", image, segments[0] + 32, length, length)
    image[MASK_HOOK:end] = code
    branch = 0x14000000 | (((MASK_HOOK - GEOMETRY_CALL) // 4) & 0x03FFFFFF)
    struct.pack_into("<III", image, GEOMETRY_CALL, branch, 0xD503201F, 0xD503201F)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(image)


if __name__ == "__main__":
    main()
