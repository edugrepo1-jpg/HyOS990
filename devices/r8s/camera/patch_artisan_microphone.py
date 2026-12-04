#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep Samsung's optional microphone features out of the HyOS test path."""
import argparse
from pathlib import Path
import re


PACKAGE = "com/samsung/android/camera/mic"
SUPPORT = re.compile(r"(?m)^(\.method public static isSupported\((?:I)?\)Z)\n.*?^\.end method", re.S | re.M)
HIDDEN_FLAGS = re.compile(r"(?m)^(\.(?:method|field) [^\n]*?)\b(?:blacklist|whitelist|greylist(?:-max-\w+)?|test-api) ")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apktool_tree", type=Path)
    parser.add_argument("framework_tree", type=Path)
    args = parser.parse_args()
    manager, = args.framework_tree.glob(f"smali*/{PACKAGE}/SemMultiMicManager.smali")
    output = args.apktool_tree / f"smali_classes3/{PACKAGE}"
    output.mkdir(parents=True, exist_ok=True)
    classes = {file.name: HIDDEN_FLAGS.sub(r"\1", file.read_text())
               for file in manager.parent.glob("SemMultiMicManager*.smali")}
    # The HyperOS audio service has no Samsung setAudioServiceConfig API.
    # Report the optional microphone extension as unavailable so camera startup
    # and basic recording can use Android's regular audio path.
    code, count = SUPPORT.subn(r"\1\n    .locals 1\n\n    const/4 v0, 0x0\n\n    return v0\n.end method",
                              classes[manager.name])
    if count != 2:
        raise ValueError("expected both Samsung microphone capability methods")
    classes[manager.name] = code
    for name, contents in classes.items():
        (output / name).write_text(contents)

    # VoiceRecognizer implements this interface even with voice capture off.
    # The separate Samsung voice engine is outside the basic capture probe.
    speech = Path("com/samsung/android/speech")
    listener, = args.framework_tree.glob(f"smali*/{speech}/SemSpeechRecognizer$ResultListener.smali")
    output = args.apktool_tree / "smali_classes3" / speech / listener.name
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(HIDDEN_FLAGS.sub(r"", listener.read_text()))


if __name__ == "__main__":
    main()
