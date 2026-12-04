#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Allow Samsung's usage bit 34 in the two Gralloc4 rejection masks."""

import hashlib
import sys
from pathlib import Path

SOURCE_SHA = "105d159f9092e187a72a87968acd4156dcade0642ceb24dfa84130af8cc3fc98"
OFFSET = 0x449B0
# movk x8, #0xffff / movk x9, #0xfffc, with shift 32
ORIGINAL = bytes.fromhex("e8ffdff289ffdff2")
# Change only the rejection bit corresponding to usage bit 34.
OPTICAL = bytes.fromhex("68ffdff209ffdff2")

path = Path(sys.argv[1])
data = path.read_bytes()
end = OFFSET + len(ORIGINAL)
if hashlib.sha256(data).hexdigest() != SOURCE_SHA or data[OFFSET:end] != ORIGINAL:
    raise SystemExit(f"Unexpected Gralloc4 validator in {path}.")
path.write_bytes(data[:OFFSET] + OPTICAL + data[end:])
