#!/usr/bin/env bash
set -Eeuo pipefail

python3 - "${HYOS_PARTITION_DIR:?}/etc" <<'PY'
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

directory = Path(sys.argv[1])
path = directory / "mixer_paths.xml"
text = path.read_text()
root = ET.fromstring(text)
controls = ("Left AMP PCM Gain", "Left Digital PCM Volume")

for name, values in {
    "gain-voip-handset": ("5", "761"),
    "gain-communication-handset": ("6", "813"),
}.items():
    matches = root.findall(f"path[@name='{name}']")
    expected = [dict(name=key, value=value) for key, value in zip(controls, values)]
    if len(matches) != 1 or [child.attrib for child in matches[0]] != expected:
        raise SystemExit(f"Unexpected r8s gain in {name}. Review the vendor calibration.")

rewritten, count = re.subn(
    r'(<path name="gain-voip-handset">)\n[\t ]*<ctl name="Left AMP PCM Gain" value="5" />'
    r'\n[\t ]*<ctl name="Left Digital PCM Volume" value="761" />',
    r'\1\n\t\t<path name="gain-communication-handset" />',
    text,
)
if count != 1:
    raise SystemExit("Expected exactly one VoIP earpiece calibration block.")
ET.fromstring(rewritten)

volume_path = directory / "audio_policy_volumes.xml"
volume = volume_path.read_text()
voice_speaker = 'volume[@stream="AUDIO_STREAM_VOICE_CALL"][@deviceCategory="DEVICE_CATEGORY_SPEAKER"]'
curves = ET.fromstring(volume).findall(voice_speaker)
expected = ["0,-2400", "33,-1600", "66,-800", "100,0"]
if len(curves) != 1 or [point.text for point in curves[0].findall("point")] != expected:
    raise SystemExit("Unexpected r8s speaker call volume curve.")

start = '<volume stream="AUDIO_STREAM_VOICE_CALL" deviceCategory="DEVICE_CATEGORY_SPEAKER">'
before, curve = volume.split(start, 1)
speaker, after = curve.split("</volume>", 1)
speaker = speaker.replace("<point>33,-1600</point>", "<point>33,-1300</point>")
speaker = speaker.replace("<point>66,-800</point>", "<point>66,-500</point>")
new_volume = before + start + speaker + "</volume>" + after
result = ET.fromstring(new_volume).find(voice_speaker)
if [point.text for point in result.findall("point")] != ["0,-2400", "33,-1300", "66,-500", "100,0"]:
    raise SystemExit("Speaker call volume curve did not update as expected.")

path.write_text(rewritten)
volume_path.write_text(new_volume)
PY
