"""Offline checks for a SkipStone Godot 4.8 Xcode project, also usable on Windows."""
import argparse
import hashlib
from pathlib import Path
import plistlib
import struct


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def validate_pack(path):
    # Godot 4.8 pack v4, unencrypted, non-sparse. MD5 here is the format's
    # per-entry consistency field, not a way to authenticate a publisher.
    data = path.read_bytes()
    signature, version, major, minor = struct.unpack_from("<4sIII", data)
    require((signature, version, major, minor) == (b"GDPC", 4, 4, 8), "Unexpected PCK format")
    base, directory = struct.unpack_from("<QQ", data, 24)
    count, = struct.unpack_from("<I", data, directory)
    cursor = directory + 4
    entries = set()
    for _ in range(count):
        length, = struct.unpack_from("<I", data, cursor)
        cursor += 4
        name = data[cursor:cursor + length].rstrip(b"\0").decode()
        cursor += length
        offset, size, checksum, flags = struct.unpack_from("<QQ16sI", data, cursor)
        cursor += 36
        start = base + offset
        require(not flags and start + size <= directory, f"Bad entry bounds or flags in {name}")
        actual = hashlib.md5(data[start:start + size], usedforsecurity=False).digest()
        require(actual == checksum, f"Corrupt data in {name}")
        entries.add(name)
    require(count == len(entries), "Duplicate pack entries")
    required = {
        "project.binary", "scenes/main.tscn.remap", "scripts/main.gdc", "ui/hud.gdc",
        "scripts/sim/flight.gdc", "scripts/haptics.gdc", "environments/world.gdc",
        "assets/world/water.res", "assets/world/grass.res", "assets/world/palms.res",
    }
    for i in range(5):
        required.update({f"assets/world/coast{i}.res", f"assets/world/ridge{i}.res",
                         f"audio/nature/{i}.wav.import"})
    required.update({"scripts/replay.gdc", "audio/nature/5.wav.import", "audio/skim.wav.import",
                     "audio/air.wav.import", "assets/abandoned/g472.png.import",
                     "environments/abandoned.gdc"})
    required.update(f"assets/abandoned/{name}.res"
                    for name in ("canopy", "east", "mill", "orchard", "silos", "west", "wharf"))
    required.update({"assets/abandoned/branches.png.import", "assets/abandoned/concrete.png.import",
                     "assets/world/capillary.res", "assets/world/mineral_surface.res"})
    missing = sorted(required - entries)
    require(not missing, f"Run Godot --import and re-export. Missing resources: {missing}")
    require(not any(p.startswith(("tests/", "tools/", "builds/")) for p in entries),
            "Development files included in PCK")
    print(f"Verified {count} PCK entries, including all six environments.")


def validate_project(root, native):
    source = root / "SkipStone"
    project = (root / "SkipStone.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
    info = plistlib.loads((source / "SkipStone-Info.plist").read_bytes())
    for suffix in ("", "~ipad"):
        require(info["UISupportedInterfaceOrientations" + suffix] == ["UIInterfaceOrientationPortrait"],
                "Unexpected device orientation")
    require({"ru", "en"} <= set(info["CFBundleLocalizations"]), "Missing language")
    require('TARGETED_DEVICE_FAMILY = "1,2"' in project, "Both iPhone and iPad required")
    privacy = plistlib.loads((root / "PrivacyInfo.xcprivacy").read_bytes())
    require(not privacy["NSPrivacyTracking"], "Tracking declared")
    require((root / "SkipStone.xcframework/ios-arm64/libgodot.a").stat().st_size > 0,
            "Missing arm64 engine")
    icon = (source / "Images.xcassets/AppIcon.appiconset/Icon-1024.png").read_bytes()
    require(struct.unpack_from(">II", icon, 16) == (1024, 1024), "Wrong App Store icon size")
    if native:
        bridge = (source / "dummy.cpp").read_text(encoding="utf-8")
        require("SkipHaptics.a" in project and "CoreHaptics.framework" in project and
                "initialize_skip_haptics();" in bridge and "deinitialize_skip_haptics();" in bridge,
                "Core Haptics bridge was not linked into this project")
    print("Verified Xcode project settings, device library, icon and privacy manifest.")
    validate_pack(root / "SkipStone.pck")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("directory", type=Path)
    cli.add_argument("--native", action="store_true", help="Require macOS-built Core Haptics plugin")
    arguments = cli.parse_args()
    validate_project(arguments.directory, arguments.native)
