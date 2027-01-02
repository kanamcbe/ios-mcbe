#!/usr/bin/env python3
"""Read-only Mach-O load-command capacity report for BeMod injection planning.

Does not modify the executable, signature, or IPA.
"""
import argparse
import hashlib
import os
import struct
import sys
import zipfile

IPA_NAME = "Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"
BINARY_IN_IPA = "Payload/minecraftpe.app/minecraftpe"
CACHE_NAME = ".bemod_cache/minecraftpe"

LC_NAMES = {
    0x1: "LC_SEGMENT",
    0x2: "LC_SYMTAB",
    0xB: "LC_DYSYMTAB",
    0xC: "LC_LOAD_DYLIB",
    0xD: "LC_ID_DYLIB",
    0x19: "LC_SEGMENT_64",
    0x1D: "LC_CODE_SIGNATURE",
    0x80000018: "LC_LOAD_WEAK_DYLIB",
    0x8000001C: "LC_RPATH",
    0x8000001F: "LC_REEXPORT_DYLIB",
    0x80000023: "LC_LOAD_UPWARD_DYLIB",
}

def read_binary(path):
    if os.path.isfile(path):
        with open(path, "rb") as f:
            return f.read()
    ipa = os.path.expanduser("~/Documents/" + IPA_NAME)
    if not os.path.isfile(ipa):
        raise FileNotFoundError("Neither cached Mach-O nor IPA found: " + path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with zipfile.ZipFile(ipa) as zf, zf.open(BINARY_IN_IPA) as src, open(path, "wb") as dst:
        while True:
            block = src.read(8 * 1024 * 1024)
            if not block:
                break
            dst.write(block)
    with open(path, "rb") as f:
        return f.read()

def parse(data):
    if len(data) < 32:
        raise ValueError("File too small for Mach-O header")
    magic = struct.unpack_from("<I", data, 0)[0]
    if magic != 0xFEEDFACF:
        raise ValueError("Expected thin 64-bit little-endian Mach-O (magic=%#x)" % magic)
    _, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from("<IiiIIIII", data, 0)
    header_end = 32 + sizeofcmds
    if header_end > len(data):
        raise ValueError("Load-command region exceeds file")
    commands = []
    first_data = len(data)
    pos = 32
    for index in range(ncmds):
        if pos + 8 > header_end:
            raise ValueError("Truncated load command header")
        cmd, cmdsize = struct.unpack_from("<II", data, pos)
        if cmdsize < 8 or pos + cmdsize > header_end:
            raise ValueError("Invalid load command size at index %d" % index)
        item = {"index": index, "cmd": cmd, "size": cmdsize, "offset": pos}
        if cmd == 0x19 and cmdsize >= 72:
            segname = data[pos + 8:pos + 24].split(b"\\0", 1)[0].decode("ascii", "replace")
            fileoff, filesize = struct.unpack_from("<QQ", data, pos + 40)
            nsects = struct.unpack_from("<I", data, pos + 64)[0]
            item.update(segment=segname, fileoff=fileoff, filesize=filesize, nsects=nsects)
            secpos = pos + 72
            for _ in range(nsects):
                if secpos + 80 > pos + cmdsize:
                    raise ValueError("Section list exceeds segment command")
                sect_offset = struct.unpack_from("<I", data, secpos + 48)[0]
                if sect_offset:
                    first_data = min(first_data, sect_offset)
                secpos += 80
        elif cmd == 0x1D and cmdsize >= 16:
            dataoff, datasize = struct.unpack_from("<II", data, pos + 8)
            item.update(signature_offset=dataoff, signature_size=datasize)
        elif cmd in (0xC, 0xD, 0x80000018, 0x8000001F, 0x80000023):
            nameoff = struct.unpack_from("<I", data, pos + 8)[0]
            item["name"] = data[pos + nameoff:pos + cmdsize].split(b"\\0", 1)[0].decode("utf-8", "replace")
        elif cmd == 0x8000001C:
            nameoff = struct.unpack_from("<I", data, pos + 8)[0]
            item["path"] = data[pos + nameoff:pos + cmdsize].split(b"\\0", 1)[0].decode("utf-8", "replace")
        commands.append(item)
        pos += cmdsize
    if pos != header_end:
        raise ValueError("Load-command byte count mismatch")
    return {
        "cputype": cputype, "cpusubtype": cpusubtype, "filetype": filetype,
        "ncmds": ncmds, "sizeofcmds": sizeofcmds, "header_end": header_end,
        "first_data": first_data, "slack": first_data - header_end,
        "commands": commands,
    }

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--binary", default=os.path.expanduser("~/Documents/" + CACHE_NAME))
    args = ap.parse_args()
    data = read_binary(args.binary)
    info = parse(data)
    print("Mach-O SHA256:", hashlib.sha256(data).hexdigest())
    print("Size:", len(data))
    print("CPU type/subtype:", hex(info["cputype"]), hex(info["cpusubtype"]))
    print("File type:", info["filetype"])
    print("Load commands:", info["ncmds"], "bytes:", info["sizeofcmds"])
    print("Header+commands end:", hex(info["header_end"]))
    print("First non-zero section data:", hex(info["first_data"]))
    print("Available header padding:", info["slack"], "bytes")
    print("\\nLoad commands:")
    for c in info["commands"]:
        name = LC_NAMES.get(c["cmd"], hex(c["cmd"]))
        extra = ""
        if "name" in c: extra = " " + c["name"]
        if "path" in c: extra = " " + c["path"]
        if "segment" in c: extra = " segment=" + c["segment"] + " fileoff=" + hex(c["fileoff"]) + " sections=" + str(c["nsects"])
        if "signature_offset" in c: extra = " signature=" + hex(c["signature_offset"]) + "+" + hex(c["signature_size"])
        print("  [%02d] %-24s size=%-4d%s" % (c["index"], name, c["size"], extra))
    print("\\nAssessment:")
    dylib_path = "@rpath/BeModBootstrap.framework/BeModBootstrap"
    needed = (24 + len(dylib_path.encode("utf-8")) + 1 + 7) & ~7
    print("LC_LOAD_DYLIB bytes needed for", dylib_path + ":", needed)
    print("Header padding sufficient:", "YES" if info["slack"] >= needed else "NO")
    print("Existing LC_RPATH:", [c.get("path") for c in info["commands"] if c["cmd"] == 0x8000001C])
    print("NOTE: read-only estimate only. Even if padding is sufficient, this does not add a load command, embed a framework, re-sign, or prove iOS will launch the modified app.")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        sys.exit("ERROR: " + str(exc))
