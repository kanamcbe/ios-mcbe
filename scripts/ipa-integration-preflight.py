#!/usr/bin/env python3
"""Read-only preflight for the exact Minecraft 1.26.71.01 + BeMod framework pair.

This tool never extracts, writes, patches, signs, or repackages the IPA.
"""
from __future__ import annotations

import argparse
import hashlib
import plistlib
import struct
import sys
import zipfile
from pathlib import Path

EXPECTED_APP_ID = "com.mojang.minecraftpe"
EXPECTED_APP_VERSION = "1.26.71"
EXPECTED_EXECUTABLE = "minecraftpe"
EXPECTED_EXECUTABLE_SHA256 = "a3fd046fb9eceec2efe52414d66eba75e6692304bcae0baf2ed1fcfbd0acd1f2"
EXPECTED_EXECUTABLE_UUID = "2420a368-8c38-342d-bb29-73dddf3b0d73"
EXPECTED_FRAMEWORK_ID = "ios-mcbe.BeModBootstrap"
EXPECTED_FRAMEWORK_EXECUTABLE = "BeModBootstrap"
EXPECTED_INSTALL_NAME = "@rpath/BeModBootstrap.framework/BeModBootstrap"
CPU_TYPE_ARM64 = 0x0100000C
MH_DYLIB = 6
LC_LOAD_DYLIB = 0x0C
LC_ID_DYLIB = 0x0D
LC_RPATH = 0x1C
LC_CODE_SIGNATURE = 0x1D
LC_BUILD_VERSION = 0x32
LC_REQ_DYLD = 0x80000000
PLATFORM_IOS = 2


class PreflightError(Exception):
    pass


def parse_macho(data: bytes, label: str) -> dict:
    if len(data) < 32:
        raise PreflightError(f"{label}: truncated Mach-O header")
    magic, cpu, subtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from(
        "<IiiIIIII", data, 0
    )
    if magic != 0xFEEDFACF:
        raise PreflightError(f"{label}: expected 64-bit little-endian Mach-O, got {magic:#x}")
    if cpu != CPU_TYPE_ARM64:
        raise PreflightError(f"{label}: expected ARM64 CPU, got {cpu:#x}")
    end = 32 + sizeofcmds
    if end > len(data):
        raise PreflightError(f"{label}: load-command area exceeds file size")
    pos = 32
    loads, rpaths, ids, platforms = [], [], [], []
    has_signature = False
    uuids = []
    for index in range(ncmds):
        if pos + 8 > end:
            raise PreflightError(f"{label}: truncated load command {index}")
        cmd, cmdsize = struct.unpack_from("<II", data, pos)
        if cmdsize < 8 or pos + cmdsize > end:
            raise PreflightError(f"{label}: invalid load command size at {index}")
        blob = data[pos:pos + cmdsize]
        base_cmd = cmd & ~LC_REQ_DYLD
        if base_cmd in (LC_LOAD_DYLIB, LC_ID_DYLIB):
            if cmdsize < 24:
                raise PreflightError(f"{label}: short dylib command")
            nameoff = struct.unpack_from("<I", blob, 8)[0]
            if nameoff >= cmdsize:
                raise PreflightError(f"{label}: invalid dylib name offset")
            name = blob[nameoff:cmdsize].split(b"\0", 1)[0].decode("utf-8", "replace")
            if base_cmd == LC_ID_DYLIB:
                ids.append(name)
            else:
                loads.append(name)
        elif base_cmd == LC_RPATH:
            if cmdsize < 12:
                raise PreflightError(f"{label}: short rpath command")
            pathoff = struct.unpack_from("<I", blob, 8)[0]
            if pathoff >= cmdsize:
                raise PreflightError(f"{label}: invalid rpath offset")
            rpaths.append(blob[pathoff:cmdsize].split(b"\0", 1)[0].decode("utf-8", "replace"))
        elif base_cmd == LC_BUILD_VERSION:
            if cmdsize < 24:
                raise PreflightError(f"{label}: short build-version command")
            platform, minos, sdk, ntools = struct.unpack_from("<IIII", blob, 8)
            platforms.append({"platform": platform, "minos": minos, "sdk": sdk})
        elif base_cmd == 0x1B:  # LC_UUID
            if cmdsize < 24:
                raise PreflightError(f"{label}: short UUID command")
            raw_uuid = blob[8:24]
            uuids.append(f"{raw_uuid[0:4].hex()}-{raw_uuid[4:6].hex()}-{raw_uuid[6:8].hex()}-{raw_uuid[8:10].hex()}-{raw_uuid[10:16].hex()}")
        elif base_cmd == LC_CODE_SIGNATURE:
            has_signature = True
        pos += cmdsize
    if pos != end:
        raise PreflightError(f"{label}: load-command byte count mismatch")
    return {
        "cpu": cpu, "filetype": filetype, "ncmds": ncmds,
        "loads": loads, "rpaths": rpaths, "ids": ids,
        "platforms": platforms, "has_signature": has_signature, "uuids": uuids,
    }


def inspect(ipa_path: Path, framework_path: Path) -> list[str]:
    report: list[str] = []
    if not ipa_path.is_file():
        raise PreflightError(f"IPA not found: {ipa_path}")
    if not framework_path.is_dir():
        raise PreflightError(f"Framework directory not found: {framework_path}")

    app_prefix = "Payload/minecraftpe.app/"
    info_member = app_prefix + "Info.plist"
    exe_member = app_prefix + EXPECTED_EXECUTABLE

    with zipfile.ZipFile(ipa_path, "r") as archive:
        names = archive.namelist()
        if names.count(info_member) != 1 or names.count(exe_member) != 1:
            raise PreflightError("IPA does not contain exactly one expected Minecraft Info.plist and executable")
        info = plistlib.loads(archive.read(info_member))
        executable = archive.read(exe_member)

    if info.get("CFBundleIdentifier") != EXPECTED_APP_ID:
        raise PreflightError(f"Unexpected app bundle ID: {info.get('CFBundleIdentifier')!r}")
    if info.get("CFBundleShortVersionString") != EXPECTED_APP_VERSION:
        raise PreflightError(f"Unexpected Minecraft version: {info.get('CFBundleShortVersionString')!r}")
    if info.get("CFBundleExecutable") != EXPECTED_EXECUTABLE:
        raise PreflightError(f"Unexpected executable name: {info.get('CFBundleExecutable')!r}")

    digest = hashlib.sha256(executable).hexdigest()
    if digest != EXPECTED_EXECUTABLE_SHA256:
        raise PreflightError(f"Minecraft executable SHA-256 mismatch: {digest}")
    app_macho = parse_macho(executable, "Minecraft executable")
    if app_macho["filetype"] != 2:
        raise PreflightError("Minecraft main executable is not MH_EXECUTE")
    if EXPECTED_EXECUTABLE_UUID not in app_macho["uuids"]:
        raise PreflightError(f"Minecraft executable UUID mismatch: {app_macho['uuids']!r}")
    if "@executable_path/Frameworks" not in app_macho["rpaths"]:
        raise PreflightError("Minecraft executable is missing the expected @executable_path/Frameworks rpath")
    if not any(p["platform"] == PLATFORM_IOS for p in app_macho["platforms"]):
        raise PreflightError("Minecraft executable is not marked for iOS")

    fw_info_path = framework_path / "Info.plist"
    fw_exe_path = framework_path / EXPECTED_FRAMEWORK_EXECUTABLE
    if not fw_info_path.is_file() or not fw_exe_path.is_file():
        raise PreflightError("Framework is missing Info.plist or its executable")
    fw_info = plistlib.loads(fw_info_path.read_bytes())
    if fw_info.get("CFBundleIdentifier") != EXPECTED_FRAMEWORK_ID:
        raise PreflightError(f"Unexpected framework bundle ID: {fw_info.get('CFBundleIdentifier')!r}")
    if fw_info.get("CFBundleExecutable") != EXPECTED_FRAMEWORK_EXECUTABLE:
        raise PreflightError("Unexpected framework executable name")
    fw_macho = parse_macho(fw_exe_path.read_bytes(), "BeMod framework")
    if fw_macho["filetype"] != MH_DYLIB:
        raise PreflightError("BeMod framework executable is not MH_DYLIB")
    if EXPECTED_INSTALL_NAME not in fw_macho["ids"]:
        raise PreflightError(f"Framework install name mismatch: {fw_macho['ids']!r}")
    if not any(p["platform"] == PLATFORM_IOS for p in fw_macho["platforms"]):
        raise PreflightError("BeMod framework is not marked for iOS")
    if not fw_macho["loads"]:
        raise PreflightError("BeMod framework has no recorded dynamic dependencies; inspect the build output")

    report.extend([
        "READ-ONLY PREFLIGHT: PASS",
        f"IPA: {ipa_path}",
        f"Minecraft: {EXPECTED_APP_ID} {EXPECTED_APP_VERSION}",
        f"Minecraft executable SHA-256: {digest}",
        f"Minecraft executable UUID: {app_macho['uuids'][0]}",
        f"Minecraft rpaths: {', '.join(app_macho['rpaths'])}",
        f"Minecraft linked frameworks: {len(app_macho['loads'])}",
        f"BeMod framework: {fw_info.get('CFBundleIdentifier')}",
        f"BeMod install name: {fw_macho['ids'][0]}",
        f"BeMod dependencies: {', '.join(fw_macho['loads'])}",
        f"BeMod code-signature command present: {fw_macho['has_signature']}",
        "No IPA member was extracted to disk or modified.",
        "No load command was patched; no signing or installation was attempted.",
    ])
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path, help="path to the original or working-copy IPA (read only)")
    parser.add_argument("framework", type=Path, help="path to BeModBootstrap.framework")
    args = parser.parse_args()
    try:
        for line in inspect(args.ipa, args.framework):
            print(line)
    except (PreflightError, OSError, zipfile.BadZipFile, plistlib.InvalidFileException) as exc:
        print(f"READ-ONLY PREFLIGHT: FAIL — {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
