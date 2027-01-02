#!/usr/bin/env python3
"""Build-specific static analyzer for Minecraft Bedrock iOS 1.26.71.01.
Uses only Python's standard library. No binary patching or signing.
"""
import argparse
import hashlib
import os
import struct
import sys
import zipfile

IPA_NAME = "Minecraft_ Play with Friends!_1.26.71_14.0_ipalibrary.me.ipa"
BINARY_IN_IPA = "Payload/minecraftpe.app/minecraftpe"
BASE = 0x100000000
METHOD_LIST = 0x0FBE0AA8
METHOD_COUNT = 63
IVAR_LIST = 0x0FBE09460
MCREATE_IVAR_OFFSET_PTR = 0x11212DB08
MASK43 = (1 << 43) - 1

def sx(value, bits):
    sign = 1 << (bits - 1)
    return value - (1 << bits) if value & sign else value

def cstr(data, off):
    if off < 0 or off >= len(data):
        return "?"
    end = data.find(b"\0", off)
    if end < 0:
        return "?"
    return data[off:end].decode("utf-8", "replace")

def load_binary(ipa_path):
    cache_dir = os.path.join(os.path.dirname(ipa_path), ".bemod_cache")
    os.makedirs(cache_dir, exist_ok=True)
    out = os.path.join(cache_dir, "minecraftpe")
    if os.path.isfile(out) and os.path.getsize(out) > 100_000_000:
        print("[cache] Using extracted Mach-O:", out)
        with open(out, "rb") as f:
            return f.read()
    print("[extract] Reading IPA:", ipa_path)
    with zipfile.ZipFile(ipa_path) as zf:
        info = zf.getinfo(BINARY_IN_IPA)
        print("[extract] Mach-O size:", info.file_size)
        with zf.open(info) as src, open(out, "wb") as dst:
            while True:
                block = src.read(8 * 1024 * 1024)
                if not block:
                    break
                dst.write(block)
    with open(out, "rb") as f:
        return f.read()

def parse_methods(data):
    methods = []
    header, count = struct.unpack_from("<II", data, METHOD_LIST)
    if count != METHOD_COUNT or header != 0x8000000C:
        raise RuntimeError("Unexpected method-list layout; this analyzer targets Minecraft 1.26.71.01")
    for i in range(count):
        e = METHOD_LIST + 8 + i * 12
        ds, dt, di = struct.unpack_from("<iii", data, e)
        sel_slot = e + ds
        raw = struct.unpack_from("<Q", data, sel_slot)[0]
        sel_off = (raw & MASK43) - BASE
        name = cstr(data, sel_off)
        typ = cstr(data, e + 4 + dt)
        imp = BASE + e + 8 + di
        methods.append({"name": name, "type": typ, "imp": imp, "entry": e})
    return methods

def adrp_target(word, pc):
    if (word & 0x9F000000) != 0x90000000:
        return None
    immlo = (word >> 29) & 3
    immhi = (word >> 5) & 0x7FFFF
    imm = sx((immhi << 2) | immlo, 21) << 12
    return (pc & ~0xFFF) + imm

def decode_ldrsw_uimm(word):
    """Decode LDRSW Xt, [Xn, #imm12*4] (unsigned-immediate form)."""
    if (word & 0xFFC00000) != 0xB9800000:
        return None
    imm = ((word >> 10) & 0xFFF) << 2
    rn = (word >> 5) & 0x1F
    rt = word & 0x1F
    return rn, rt, imm

def find_mcreate_refs(data):
    """Find ADRP-to-page followed immediately by LDRSW of the exact ivar slot."""
    target_page = MCREATE_IVAR_OFFSET_PTR & ~0xFFF
    hits = []
    start = 0xC000
    end = min(len(data) - 8, 0xFBB1050 + start)
    for off in range(start, end, 4):
        word = struct.unpack_from("<I", data, off)[0]
        page = adrp_target(word, BASE + off)
        if page != target_page:
            continue
        adrp_rd = word & 0x1F
        load_word = struct.unpack_from("<I", data, off + 4)[0]
        decoded = decode_ldrsw_uimm(load_word)
        if decoded is None:
            continue
        rn, rt, imm = decoded
        if rn == adrp_rd and imm == (MCREATE_IVAR_OFFSET_PTR & 0xFFF):
            hits.append({
                "adrp": BASE + off,
                "load": BASE + off + 4,
                "base_reg": adrp_rd,
                "dest_reg": rt,
                "offset": imm,
                "adrp_word": word,
                "load_word": load_word,
            })
    return hits

def nearest_method(methods, address):
    ordered = sorted(methods, key=lambda x: x["imp"])
    prior = [m for m in ordered if m["imp"] <= address]
    if not prior:
        return "?"
    m = prior[-1]
    return m["name"] + " (IMP " + hex(m["imp"]) + ")"

def print_methods(methods, filter_text=None):
    for m in methods:
        if filter_text is None or filter_text.lower() in m["name"].lower():
            print(f'{m["imp"]:#x}  {m["name"]:<48} {m["type"]}')

def mode_mcreate(data, methods):
    print("=== exact mCreateGame ivar-offset loads ===")
    print("ivar-offset global:", hex(MCREATE_IVAR_OFFSET_PTR))
    hits = find_mcreate_refs(data)
    print("Exact ADRP + LDRSW references:", len(hits))
    for h in hits:
        print(f"\\n--- reference at {h['adrp']:#x} ---")
        print(f"ADRP {h['adrp']:#x}: {h['adrp_word']:#010x}")
        print(f"LDRSW {h['load']:#x}: {h['load_word']:#010x}  ; [X{h['base_reg']}, +{h['offset']:#x}] -> X{h['dest_reg']}")
        center = h["adrp"] - BASE
        lo = max(0xC000, center - 0x20)
        hi = min(len(data) - 4, center + 0x30)
        print("  nearby instructions:")
        for off in range(lo, hi, 4):
            word = struct.unpack_from("<I", data, off)[0]
            mark = ">" if off == center or off == center + 4 else " "
            print(f"  {mark} {BASE+off:#x}: {word:#010x}")
    print("\\nNote: exact references prove access to the mCreateGame ivar-offset global, not by themselves assignment or invocation.")
    print("\\n=== related Objective-C method selectors (exact IMPs) ===")
    for m in methods:
        if any(k in m["name"].lower() for k in ("create", "game", "app", "view", "init")):
            print(f'{m["imp"]:#x}  {m["name"]}  {m["type"]}')

def mode_lifecycle(data, methods):
    keys = ("startApp", "shutdownApp", "viewDidLoad", "viewWillAppear",
            "viewDidAppear", "viewWillDisappear", "dealloc", "onAppInit",
            "getMinecraftGame", "createPlatform")
    print("=== lifecycle candidates ===")
    for m in methods:
        if any(k.lower() in m["name"].lower() for k in keys):
            print(f'\n{m["imp"]:#x}  {m["name"]}  {m["type"]}')
            off = m["imp"] - BASE
            for p in range(off, min(off + 0x30, len(data) - 3), 4):
                print(f"  {BASE+p:#x}: {struct.unpack_from('<I', data, p)[0]:#010x}")

def mode_all(data, methods):
    print("=== binary ===")
    print("size:", len(data), "sha256:", hashlib.sha256(data).hexdigest())
    print("=== all Objective-C methods ===")
    print_methods(methods)
    print()
    mode_mcreate(data, methods)
    print()
    mode_lifecycle(data, methods)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=("all", "mCreateGame", "lifecycle", "report"))
    ap.add_argument("--ipa", default=os.path.join(os.path.expanduser("~/Documents"), IPA_NAME))
    args = ap.parse_args()
    if not os.path.isfile(args.ipa):
        sys.exit("IPA not found: " + args.ipa)
    data = load_binary(args.ipa)
    methods = parse_methods(data)
    if args.mode == "mCreateGame":
        mode_mcreate(data, methods)
    elif args.mode == "lifecycle":
        mode_lifecycle(data, methods)
    elif args.mode == "report":
        print("Minecraft 1.26.71.01 static analysis report")
        print("Mach-O bytes:", len(data))
        print("SHA256:", hashlib.sha256(data).hexdigest())
        print("Objective-C methods:", len(methods))
        print("Exact mCreateGame ivar-offset loads:", len(find_mcreate_refs(data)))
        print("Lifecycle candidates:")
        for m in methods:
            if any(k.lower() in m["name"].lower() for k in ("startApp", "shutdownApp", "viewDidLoad", "getMinecraftGame")):
                print(hex(m["imp"]), m["name"])
    else:
        mode_all(data, methods)

if __name__ == "__main__":
    main()
