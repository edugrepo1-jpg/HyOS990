#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Adapt Xiaomi's donor camera to the r8s proximity sensor and primary lenses."""
from pathlib import Path
import sys


PROXIMITY_CHECK = """    const/high16 v4, 0x40400000    # 3.0f

    cmpl-float v3, v3, v4

    if-lez v3, :cond_1"""
PROXIMITY_FIX = """    iget-object v4, p1, Landroid/hardware/SensorEvent;->sensor:Landroid/hardware/Sensor;

    invoke-virtual {v4}, Landroid/hardware/Sensor;->getMaximumRange()F

    move-result v4

    cmpg-float v4, v3, v4

    if-gez v4, :goto_1

""" + PROXIMITY_CHECK

ROLE_INSERT = """    :cond_8
    monitor-exit p0
    :try_end_3"""
ROLE_FIX = """    :cond_8
    const/4 v4, 0x0

    invoke-direct {p0, v4}, Lx6/d;->hyosRegisterPrimaryLens(I)V

    const/4 v4, 0x1

    invoke-direct {p0, v4}, Lx6/d;->hyosRegisterPrimaryLens(I)V

    monitor-exit p0
    :try_end_3"""


def replace_once(text, anchor, replacement, label):
    if text.count(anchor) != 1:
        raise ValueError(f"expected one matching {label} block in the donor camera")
    return text.replace(anchor, replacement)


def main():
    decoded = Path(sys.argv[1])
    proximity = decoded / "smali/F1/F3.smali"
    roles = decoded / "smali/x6/d.smali"
    proximity_code = replace_once(
        proximity.read_text(), PROXIMITY_CHECK, PROXIMITY_FIX, "proximity check"
    )
    role_code = replace_once(roles.read_text(), ROLE_INSERT, ROLE_FIX, "camera role loop")
    helper = Path(__file__).with_name("primary_lens.smali").read_text()
    proximity.write_text(proximity_code)
    roles.write_text(role_code + "\n" + helper)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        sys.exit(f"Could not adapt Xiaomi camera for r8s: {error}")
