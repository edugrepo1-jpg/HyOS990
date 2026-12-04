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

# CS35L41 supports PCM amp gain through 0x14. Digital 817 is unity.
speaker_paths = {
    f"gain-{route}-{layout}": channels
    for route in ("communication", "voip", "video_call", "media")
    for layout, channels in (("speaker", ("Right",)), ("dual-speaker", ("Left", "Right")))
}
speaker_paths["gain-media-speaker2"] = ("Left",)
for name, channels in speaker_paths.items():
    matches = root.findall(f"path[@name='{name}']")
    expected = {
        f"{channel} {control}": value
        for channel in channels
        for control, value in (("AMP PCM Gain", "18"), ("Digital PCM Volume", "817"))
    }
    if len(matches) != 1 or len(matches[0]) != len(expected) or {
        control.get("name"): control.get("value") for control in matches[0]
    } != expected:
        raise SystemExit(f"Unexpected r8s speaker controls in {name}.")
    pattern = rf'(<path name="{re.escape(name)}">)(.*?)(</path>)'
    rewritten, count = re.subn(
        pattern,
        lambda m: m[1] + m[2].replace('AMP PCM Gain" value="18"', 'AMP PCM Gain" value="20"') + m[3],
        rewritten,
        flags=re.DOTALL,
    )
    if count != 1:
        raise SystemExit(f"Could not update the speaker gain in {name}.")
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
speaker = speaker.replace("<point>33,-1600</point>", "<point>33,-1000</point>")
speaker = speaker.replace("<point>66,-800</point>", "<point>66,-200</point>")
new_volume = before + start + speaker + "</volume>" + after

# Give music its own speaker curve so other streams retain the shared reference.
music_speaker = 'volume[@stream="AUDIO_STREAM_MUSIC"][@deviceCategory="DEVICE_CATEGORY_SPEAKER"]'
media_curve = "DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE"
defaults = ET.parse(directory / "default_volume_tables.xml").getroot()
reference = defaults.find(f"reference[@name='{media_curve}']")
music = ET.fromstring(volume).findall(music_speaker)
if reference is None or [p.text for p in reference.findall("point")] != [
    "1,-5800", "20,-4000", "60,-1700", "100,0"
] or len(music) != 1 or music[0].get("ref") != media_curve:
    raise SystemExit("Unexpected r8s speaker media volume curve.")

music_points = ["1,-5800", "20,-3400", "60,-1100", "100,0"]
music_start = '<volume stream="AUDIO_STREAM_MUSIC" deviceCategory="DEVICE_CATEGORY_SPEAKER"'
music_replacement = (
    music_start + ">\n"
    + "".join(f"        <point>{point}</point>\n" for point in music_points)
    + "    </volume>"
)
new_volume, count = re.subn(
    re.escape(music_start) + rf'\s+ref="{media_curve}"\s*/>',
    music_replacement,
    new_volume,
)
result = ET.fromstring(new_volume)
if count != 1 or [p.text for p in result.find(music_speaker).findall("point")] != music_points:
    raise SystemExit("Speaker media volume curve did not update as expected.")
if [p.text for p in result.find(voice_speaker).findall("point")] != ["0,-2400", "33,-1000", "66,-200", "100,0"]:
    raise SystemExit("Speaker call volume curve did not update as expected.")

path.write_text(rewritten)
volume_path.write_text(new_volume)
PY
