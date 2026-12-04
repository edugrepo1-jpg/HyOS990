#!/usr/bin/env python3
"""Check required SamsungCamera libraries against a staged Android port."""
import argparse
from pathlib import Path, PurePosixPath
import sys
import xml.etree.ElementTree as ET


ANDROID = "{http://schemas.android.com/apk/res/android}"
PACKAGE = "com.sec.android.app.camera"


def partition_roots(port):
    system = port / "system"
    if (system / "system").is_dir():
        system /= "system"
    return {
        "system": system,
        **{name: port / name for name in ("system_ext", "product", "vendor", "odm")},
    }


def required_libraries(application, tag):
    return {
        item.attrib[ANDROID + "name"]
        for item in application.findall(tag)
        if item.get(ANDROID + "required", "true") == "true"
    }


def partition_path(location, partitions):
    parts = PurePosixPath(location).parts
    if len(parts) >= 3 and parts[0] == "/" and parts[1] in partitions:
        return partitions[parts[1]].joinpath(*parts[2:])
    return None


def readable_file(path, partitions, port):
    seen = set()
    while path:
        parent = path.parent.resolve()
        if not parent.is_relative_to(port):
            return False
        path = parent / path.name
        if not path.is_symlink():
            return path.is_file()
        if path in seen:
            break
        seen.add(path)
        target = path.readlink()
        path = partition_path(target, partitions) if target.is_absolute() else path.parent / target
    return False


def registered_java_libraries(partitions, port):
    available = set()
    for partition in partitions.values():
        for directory in ("permissions", "sysconfig"):
            for config in (partition / "etc" / directory).glob("*.xml"):
                for library in ET.parse(config).getroot().findall("library"):
                    path = partition_path(library.attrib["file"], partitions)
                    if readable_file(path, partitions, port):
                        available.add(library.attrib["name"])
    return available


def public_arm64_libraries(partitions, port):
    available = set()
    vendor = partitions["vendor"]
    lists = [(vendor / "etc/public.libraries.txt", vendor, "")]
    for name in ("system", "system_ext", "product"):
        partition = partitions[name]
        for config in (partition / "etc").glob("public.libraries-*.txt"):
            company = config.name.removeprefix("public.libraries-").removesuffix(".txt")
            lists.append((config, partition, company))
    for config, partition, company in lists:
        if not config.is_file():
            continue
        for line in config.read_text().splitlines():
            columns = line.partition("#")[0].split()
            if not columns or "32" in columns[1:]:
                continue
            soname = columns[0]
            if company and not (soname.startswith("lib") and soname.endswith(f".{company}.so")):
                raise ValueError(f"{config}: {soname} must use the .{company}.so suffix")
            if readable_file(partition / "lib64" / soname, partitions, port):
                available.add(soname)
    return available


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path, help="decoded SamsungCamera AndroidManifest.xml")
    parser.add_argument("port", type=Path, help="directory containing staged Android partitions")
    args = parser.parse_args()
    port = args.port.resolve()
    partitions = partition_roots(port)
    if not (partitions["system"] / "etc").is_dir() or not (partitions["vendor"] / "etc").is_dir():
        parser.error("the port must contain staged system and vendor partitions")
    manifest = ET.parse(args.manifest).getroot()
    application = manifest.find("application")
    if manifest.get("package") != PACKAGE or application is None:
        parser.error(f"the manifest must contain an application for {PACKAGE}")
    missing_java = required_libraries(application, "uses-library") - registered_java_libraries(partitions, port)
    missing_native = required_libraries(application, "uses-native-library") - public_arm64_libraries(partitions, port)
    for kind, missing in (("Java", missing_java), ("native ARM64", missing_native)):
        for name in sorted(missing):
            print(f"Missing {kind} library: {name}", file=sys.stderr)
    if missing_java or missing_native:
        return 1
    print("Required Java and public ARM64 libraries are present.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ET.ParseError, KeyError, OSError, ValueError) as error:
        sys.exit(f"Could not check SamsungCamera prerequisites: {error}")
