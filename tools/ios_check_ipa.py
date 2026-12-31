"""Inspect the actual IPA before distribution. No signing material is required."""
import hashlib
from pathlib import Path
import plistlib
import struct
import sys
import zipfile


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def verify(ipa, pack):
    base = "Payload/SkipStone.app/"
    with zipfile.ZipFile(ipa) as z:
        names = z.namelist()
        require(z.testzip() is None, "Damaged IPA")
        require(len(names) == len(set(names)), "Duplicate paths")
        require(all(name == "Payload/" or (name.startswith(base) and ".." not in name.split("/"))
                    for name in names), "Unexpected IPA layout")
        require(not any(name.endswith((".p12", ".p8", ".mobileprovision", ".pem")) for name in names),
                "Signing material must stay local")
        info = plistlib.loads(z.read(base + "Info.plist"))
        require(info["CFBundlePackageType"] == "APPL", "Expected an application")
        require(info["CFBundleIdentifier"] == "com.tutovegor773.skipstone", "Wrong bundle identifier")
        require("iPhoneOS" in info["CFBundleSupportedPlatforms"], "Not an iOS device application")
        require(set(info["UIDeviceFamily"]) == {1, 2}, "Missing device family")
        executable = base + info["CFBundleExecutable"]
        require(z.getinfo(executable).external_attr >> 16 & 0o111, "Missing execute permission")
        with z.open(executable) as binary:
            magic, cpu, subtype, kind = struct.unpack("<IIII", binary.read(16))
        require((magic,cpu,kind) == (0xfeedfacf,0x0100000c,2), "Expected an arm64 Mach-O executable")
        bundled = z.read(base + "SkipStone.pck")
        require(bundled == pack.read_bytes(), "The game data differs from the checked Xcode export")
        require(base + "PrivacyInfo.xcprivacy" in names, "Missing privacy manifest")
        print(f"Verified {ipa.name}: {len(names)} entries, {executable} arm64, iPhone + iPad")
        print("PCK SHA-256", hashlib.sha256(bundled).hexdigest())


if __name__ == "__main__":
    verify(Path(sys.argv[1]), Path(sys.argv[2]))
