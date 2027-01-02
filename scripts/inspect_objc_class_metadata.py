#!/usr/bin/env python3
"""Read-only Objective-C class metadata inspector for a 64-bit Mach-O in an IPA.

This tool does not extract or modify the IPA. It follows known class VM
addresses and reports class/ivar/method metadata, including relative method
lists. It is an inspection aid, not a runtime hook generator.
"""
from __future__ import annotations

import argparse
import struct
import sys
import zipfile
from dataclasses import dataclass
from pathlib import Path

MH_MAGIC_64 = 0xFEEDFACF
LC_SEGMENT_64 = 0x19
LC_DYLD_CHAINED_FIXUPS = 0x80000034
DYLD_CHAINED_PTR_64 = 2
CPU_TYPE_ARM64 = 0x0100000C
POINTER_MASK = 0x0000FFFFFFFFFFFF


def decode_chained_ptr64(raw: int) -> tuple[int | None, int, bool]:
    bind = bool((raw >> 63) & 1)
    next_delta = (raw >> 51) & 0xFFF
    if bind:
        return None, next_delta, True
    target = raw & ((1 << 36) - 1)
    high8 = (raw >> 36) & 0xFF
    return target | (high8 << 56), next_delta, False


class InspectError(Exception):
    pass


@dataclass(frozen=True)
class Segment:
    name: str
    vmaddr: int
    vmsize: int
    fileoff: int
    filesize: int


@dataclass(frozen=True)
class Section:
    segment: str
    name: str
    vmaddr: int
    size: int


class MachO:
    def __init__(self, data: bytes):
        self.data = data
        if len(data) < 32:
            raise InspectError("truncated Mach-O header")
        magic, cpu, _, _, ncmds, sizeofcmds, _, _ = struct.unpack_from(
            "<IiiIIIII", data, 0
        )
        if magic != MH_MAGIC_64 or cpu != CPU_TYPE_ARM64:
            raise InspectError("expected a 64-bit ARM64 little-endian Mach-O")
        command_end = 32 + sizeofcmds
        if command_end > len(data):
            raise InspectError("load-command area exceeds file")
        self.segments: list[Segment] = []
        self.sections: list[Section] = []
        self.chained_pointers: dict[int, int] = {}
        fixups_command = None
        pos = 32
        for index in range(ncmds):
            if pos + 8 > command_end:
                raise InspectError(f"truncated load command {index}")
            cmd, cmdsize = struct.unpack_from("<II", data, pos)
            if cmdsize < 8 or pos + cmdsize > command_end:
                raise InspectError(f"invalid load command size at {index}")
            if cmd == LC_DYLD_CHAINED_FIXUPS:
                if cmdsize < 16:
                    raise InspectError("short LC_DYLD_CHAINED_FIXUPS")
                dataoff, datasize = struct.unpack_from("<II", data, pos + 8)
                if dataoff + datasize > len(data):
                    raise InspectError("chained-fixups payload exceeds file")
                if fixups_command is not None:
                    raise InspectError("multiple LC_DYLD_CHAINED_FIXUPS commands")
                fixups_command = (dataoff, datasize)
            if cmd == LC_SEGMENT_64:
                if cmdsize < 72:
                    raise InspectError("short LC_SEGMENT_64")
                fields = struct.unpack_from("<II16sQQQQiiII", data, pos)
                name = fields[2].split(b"\0", 1)[0].decode("ascii", "replace")
                vmaddr, vmsize, fileoff, filesize = fields[3:7]
                nsects = fields[9]
                if fileoff + filesize > len(data):
                    raise InspectError(f"segment {name} exceeds file")
                self.segments.append(Segment(name, vmaddr, vmsize, fileoff, filesize))
                section_pos = pos + 72
                if 72 + nsects * 80 > cmdsize:
                    raise InspectError(f"section table exceeds segment command for {name}")
                for section_index in range(nsects):
                    sec = struct.unpack_from("<16s16sQQIIIIIIII", data, section_pos + section_index * 80)
                    section_name = sec[0].split(b"\0", 1)[0].decode("ascii", "replace")
                    section_segment = sec[1].split(b"\0", 1)[0].decode("ascii", "replace")
                    self.sections.append(Section(section_segment, section_name, sec[2], sec[3]))
            pos += cmdsize
        if pos != command_end:
            raise InspectError("load-command byte count mismatch")
        if fixups_command is not None:
            self._parse_chained_fixups(*fixups_command)

    def _parse_chained_fixups(self, dataoff: int, datasize: int) -> None:
        end = dataoff + datasize
        if datasize < 28:
            raise InspectError("truncated chained-fixups header")
        version, starts_offset, _, _, _, _, _ = struct.unpack_from("<7I", self.data, dataoff)
        if version != 0:
            raise InspectError(f"unsupported chained-fixups version {version}")
        starts = dataoff + starts_offset
        if starts_offset < 28 or starts + 4 > end:
            raise InspectError("invalid chained-fixups starts offset")
        seg_count = struct.unpack_from("<I", self.data, starts)[0]
        if seg_count > len(self.segments) or starts + 4 + seg_count * 4 > end:
            raise InspectError("invalid chained-fixups segment table")
        for seg_index in range(seg_count):
            relative = struct.unpack_from("<I", self.data, starts + 4 + seg_index * 4)[0]
            if relative == 0:
                continue
            info = starts + relative
            if info + 22 > end:
                raise InspectError("truncated chained segment header")
            size, page_size, pointer_format = struct.unpack_from("<HHH", self.data, info)
            segment_offset = struct.unpack_from("<Q", self.data, info + 8)[0]
            page_count = struct.unpack_from("<H", self.data, info + 20)[0]
            if size < 22 + page_count * 2 or info + size > end or not page_size:
                raise InspectError("invalid chained segment size/page table")
            if pointer_format != DYLD_CHAINED_PTR_64:
                raise InspectError(f"unsupported chained pointer format {pointer_format}")
            seg = self.segments[seg_index]
            if segment_offset != seg.vmaddr - min(item.vmaddr for item in self.segments):
                raise InspectError("chained segment offset does not match Mach-O segment")
            page_starts = struct.unpack_from(f"<{page_count}H", self.data, info + 22) if page_count else ()
            overflow_base = info + 22 + page_count * 2
            overflow_count = (size - 22 - page_count * 2) // 2
            for page_index, page_start in enumerate(page_starts):
                if page_start == 0xFFFF:
                    continue
                chain_starts = []
                if page_start & 0x8000:
                    oi = page_start & 0x7FFF
                    if oi >= overflow_count:
                        raise InspectError("chained multi-start index exceeds overflow table")
                    while oi < overflow_count:
                        item = struct.unpack_from("<H", self.data, overflow_base + oi * 2)[0]
                        chain_starts.append(item & 0x7FFF)
                        oi += 1
                        if item & 0x8000:
                            break
                    else:
                        raise InspectError("unterminated chained multi-start list")
                else:
                    chain_starts.append(page_start)
                for chain_start in chain_starts:
                    location = seg.fileoff + page_index * page_size + chain_start
                    page_end = seg.fileoff + (page_index + 1) * page_size
                    if chain_start >= page_size or location + 8 > min(page_end, seg.fileoff + seg.filesize):
                        raise InspectError("chained pointer starts outside file-backed page")
                    for _ in range(page_size // 4 + 1):
                        if location + 8 > seg.fileoff + seg.filesize:
                            raise InspectError("chained pointer exceeds file-backed segment")
                        raw = struct.unpack_from("<Q", self.data, location)[0]
                        target, next_delta, bind = decode_chained_ptr64(raw)
                        if not bind:
                            vm_location = seg.vmaddr + location - seg.fileoff
                            self.chained_pointers[vm_location] = target
                        if not next_delta:
                            break
                        location += next_delta * 4
                        if location + 8 > page_end:
                            raise InspectError("chained pointer crosses page boundary")
                    else:
                        raise InspectError("chained pointer walk exceeded page limit")

    def pointer_at(self, vmaddr: int) -> int:
        if vmaddr in self.chained_pointers:
            return self.chained_pointers[vmaddr]
        return self.u64(vmaddr)

    def offset(self, vmaddr: int, size: int = 1) -> int:
        for seg in self.segments:
            delta = vmaddr - seg.vmaddr
            if 0 <= delta and delta + size <= seg.filesize:
                return seg.fileoff + delta
        raise InspectError(f"VM address is not file-backed: 0x{vmaddr:x}")

    def read(self, vmaddr: int, size: int) -> bytes:
        off = self.offset(vmaddr, size)
        return self.data[off:off + size]

    def u64(self, vmaddr: int) -> int:
        return struct.unpack("<Q", self.read(vmaddr, 8))[0]

    def i32(self, vmaddr: int) -> int:
        return struct.unpack("<i", self.read(vmaddr, 4))[0]

    def cstring(self, vmaddr: int, limit: int = 4096) -> str:
        try:
            off = self.offset(vmaddr)
        except InspectError as exc:
            raise InspectError(f"string pointer 0x{vmaddr:x} is not file-backed: {exc}") from exc
        end = self.data.find(b"\0", off, min(len(self.data), off + limit))
        if end < 0:
            owner = next(
                (seg for seg in self.segments
                 if seg.vmaddr <= vmaddr < seg.vmaddr + seg.filesize),
                None,
            )
            segment = (
                f"{owner.name} vm=0x{owner.vmaddr:x} file=0x{owner.fileoff:x} "
                f"filesize=0x{owner.filesize:x}"
                if owner else "no file-backed segment"
            )
            sample = self.data[off:off + 32].hex()
            raise InspectError(
                f"unterminated string at VM 0x{vmaddr:x} (file offset 0x{off:x}; "
                f"{segment}; first32={sample})"
            )
        return self.data[off:end].decode("utf-8", "replace")


def pointer(value: int) -> int:
    # Preserve low bits: C-string and relative-selector targets may be unaligned.
    return value & POINTER_MASK


def objc_data_pointer(value: int) -> int:
    # class_t.data contains FAST_DATA/low-bit flags; clear them only here.
    return pointer(value) & ~0x7


def safe_string(macho: MachO, address: int) -> str:
    if not address:
        return "-"
    try:
        return macho.cstring(address)
    except InspectError:
        return f"<unresolved@0x{address:x}>"


def describe_methods(macho: MachO, list_address: int, label: str) -> list[str]:
    if not list_address:
        return [f"  {label}: none"]
    flags, count = struct.unpack("<II", macho.read(list_address, 8))
    relative = bool(flags & 0x80000000)
    direct_selectors = bool(flags & 0x40000000)
    stride = flags & 0x0000FFFF
    minimum = 12 if relative else 24
    if stride < minimum or stride > 256:
        raise InspectError(
            f"{label}: implausible entry size {stride} (flags 0x{flags:08x})"
        )
    if count > 10000:
        raise InspectError(f"{label}: implausible method count {count}")
    lines = [
        f"  {label}: count={count}, entrySize={stride}, "
        f"relative={relative}, directSelectors={direct_selectors}"
    ]
    for index in range(count):
        entry = list_address + 8 + index * stride
        if relative:
            name_target = entry + macho.i32(entry)
            types_target = entry + 4 + macho.i32(entry + 4)
            imp = entry + 8 + macho.i32(entry + 8)
            if not direct_selectors:
                try:
                    name_target = pointer(macho.pointer_at(name_target))
                except InspectError:
                    name_target = 0
        else:
            name_target = pointer(macho.pointer_at(entry))
            types_target = pointer(macho.pointer_at(entry + 8))
            imp = pointer(macho.pointer_at(entry + 16))
        selector = safe_string(macho, name_target)
        types = safe_string(macho, types_target)
        lines.append(f"    [{index:02d}] {selector}  types={types}  IMP=0x{imp:x}")
    return lines



def find_method(macho: MachO, list_address: int, selector: str) -> tuple[str, int]:
    """Return the encoded type string and IMP for an exact selector."""
    if not list_address:
        raise InspectError("class has no instance method list")
    flags, count = struct.unpack("<II", macho.read(list_address, 8))
    relative = bool(flags & 0x80000000)
    direct_selectors = bool(flags & 0x40000000)
    stride = flags & 0x0000FFFF
    if stride < (12 if relative else 24) or stride > 256 or count > 10000:
        raise InspectError("invalid method-list header")
    for index in range(count):
        entry = list_address + 8 + index * stride
        if relative:
            name_target = entry + macho.i32(entry)
            types_target = entry + 4 + macho.i32(entry + 4)
            imp = entry + 8 + macho.i32(entry + 8)
            if not direct_selectors:
                name_target = pointer(macho.pointer_at(name_target))
        else:
            name_target = pointer(macho.pointer_at(entry))
            types_target = pointer(macho.pointer_at(entry + 8))
            imp = pointer(macho.pointer_at(entry + 16))
        if macho.cstring(name_target) == selector:
            return macho.cstring(types_target), imp
    raise InspectError(f"required selector not found: {selector}")

def describe_ivars(macho: MachO, list_address: int) -> list[str]:
    if not list_address:
        return ["  ivars: none"]
    stride, count = struct.unpack("<II", macho.read(list_address, 8))
    if stride < 32 or stride > 256 or count > 4096:
        raise InspectError(f"implausible ivar list header: entrySize={stride}, count={count}")
    lines = [f"  ivars: count={count}, entrySize={stride}"]
    for index in range(count):
        entry = list_address + 8 + index * stride
        offset_pointer = pointer(macho.pointer_at(entry))
        name_pointer = pointer(macho.pointer_at(entry + 8))
        type_pointer = pointer(macho.pointer_at(entry + 16))
        try:
            offset = macho.i32(offset_pointer) if offset_pointer else -1
        except InspectError:
            offset = -1
        name = safe_string(macho, name_pointer)
        types = safe_string(macho, type_pointer)
        lines.append(f"    [{index:02d}] {name}  type={types}  offset={offset}")
    return lines


def resolve_class_ro(macho: MachO, data_bits: int) -> tuple[int, bytes, str, str]:
    """Resolve class_t.data as direct class_ro_t or realized class_rw_t.

    For current 64-bit objc4 class_rw_t layouts, the ro pointer is at +8; +24 is probed for older variants.
    Validate the candidate's name string and method-list header before using it.
    """
    data_address = objc_data_pointer(data_bits)
    candidates = [("direct", data_address)]
    for offset in (8, 24):
        try:
            candidates.append((f"rw+{offset}", objc_data_pointer(macho.pointer_at(data_address + offset))))
        except InspectError:
            pass
    failures = []
    for layout, ro_address in candidates:
        try:
            ro = macho.read(ro_address, 72)
            name_address = pointer(macho.pointer_at(ro_address + 24))
            name = macho.cstring(name_address)
            if not name or name.startswith("<"):
                raise InspectError("class name is not a valid file-backed string")
            methods_address = pointer(macho.pointer_at(ro_address + 32))
            if methods_address:
                flags, count = struct.unpack("<II", macho.read(methods_address, 8))
                relative = bool(flags & 0x80000000)
                stride = flags & 0xffff
                if count > 10000 or stride < (12 if relative else 24) or stride > 256:
                    raise InspectError("implausible method-list header")
            return ro_address, ro, name, layout
        except (InspectError, struct.error) as exc:
            failures.append(f"{layout}@0x{ro_address:x}: {exc}")
    raise InspectError("cannot resolve class_ro_t (" + "; ".join(failures) + ")")


def find_class_addresses(macho: MachO, expected_name: str) -> list[int]:
    """Find class_t addresses through Objective-C class-list sections."""
    found = []
    seen = set()
    for section in macho.sections:
        if section.name not in ("__objc_classlist", "__objc_nlclslist"):
            continue
        if section.size % 8:
            raise InspectError(f"{section.segment},{section.name}: size is not pointer-aligned")
        for offset in range(0, section.size, 8):
            class_address = pointer(macho.u64(section.vmaddr + offset))
            if not class_address or class_address in seen:
                continue
            seen.add(class_address)
            try:
                data_bits = macho.u64(class_address + 32)
                _, _, actual_name, _ = resolve_class_ro(macho, data_bits)
            except (InspectError, struct.error):
                continue
            if actual_name == expected_name:
                found.append(class_address)
    return found


def inspect_class(macho: MachO, class_address: int, depth: int = 0) -> list[str]:
    # User-supplied class addresses may retain arm64e/PAC high bits from a
    # previous pointer dump. Normalize them to the 48-bit Mach-O VM address.
    class_address = pointer(class_address)
    indent = "  " * depth
    try:
        isa = pointer(macho.pointer_at(class_address))
        superclass = pointer(macho.pointer_at(class_address + 8))
        data_bits = macho.u64(class_address + 32)
        ro_address, ro, name, layout = resolve_class_ro(macho, data_bits)
        methods_address = pointer(macho.pointer_at(ro_address + 32))
        ivars_address = pointer(macho.pointer_at(ro_address + 48))
    except (InspectError, struct.error) as exc:
        raise InspectError(f"class at 0x{class_address:x}: {exc}") from exc

    lines = [
        f"{indent}CLASS {name} @0x{class_address:x}",
        f"{indent}  superclass=0x{superclass:x} metaclass=0x{isa:x} class_ro=0x{ro_address:x} layout={layout}",
    ]
    lines.extend(indent + x for x in describe_methods(macho, methods_address, "instance methods"))
    lines.extend(indent + x for x in describe_ivars(macho, ivars_address))

    if isa:
        try:
            meta_ro_address = pointer(macho.pointer_at(isa + 32))
            meta_ro = macho.read(meta_ro_address, 72)
            class_methods = pointer(macho.pointer_at(meta_ro_address + 32))
            lines.extend(indent + x for x in describe_methods(macho, class_methods, "class methods"))
        except (InspectError, struct.error) as exc:
            lines.append(f"{indent}  class methods: unresolved ({exc})")
    return lines


def load_executable(path: Path, member: str | None) -> bytes:
    if path.suffix.lower() == ".ipa":
        with zipfile.ZipFile(path, "r") as archive:
            candidates = [n for n in archive.namelist()
                          if n.endswith("/minecraftpe.app/minecraftpe")]
            if member:
                candidates = [n for n in candidates if n == member]
            if len(candidates) != 1:
                raise InspectError(f"expected one Minecraft executable, found {len(candidates)}")
            return archive.read(candidates[0])
    return path.read_bytes()


def parse_class_arg(value: str) -> tuple[str, int]:
    if "=" not in value:
        raise argparse.ArgumentTypeError("use NAME=0xVMADDRESS")
    name, raw = value.split("=", 1)
    try:
        address = int(raw, 0)
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"invalid address: {raw}") from exc
    if not name or address <= 0:
        raise argparse.ArgumentTypeError("class name and positive address are required")
    return name, address


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=Path, help="Minecraft IPA or extracted minecraftpe executable")
    parser.add_argument("--require-method", action="append", default=[], metavar="SELECTOR=TYPE",
                        help="require an instance selector with exact Objective-C type encoding; repeatable")
    parser.add_argument("--class", dest="classes", action="append", type=parse_class_arg,
                        default=[], metavar="NAME=0xADDRESS",
                        help="known Objective-C class VM address; repeat for each class")
    parser.add_argument("--find-class", dest="find_classes", action="append", default=[],
                        metavar="NAME", help="discover a class by name via __objc_classlist")
    args = parser.parse_args()
    try:
        macho = MachO(load_executable(args.binary, None))
        requested_classes = list(args.classes)
        for class_name in args.find_classes:
            addresses = find_class_addresses(macho, class_name)
            if len(addresses) != 1:
                raise InspectError(f"class discovery for {class_name!r} found {len(addresses)} matches: "
                                   + ", ".join(f"0x{x:x}" for x in addresses))
            requested_classes.append((class_name, addresses[0]))
            print(f"DISCOVERED CLASS {class_name} @0x{addresses[0]:x}")
        if not requested_classes:
            raise InspectError("provide --class or --find-class")
        for expected_name, address in requested_classes:
            lines = inspect_class(macho, address)
            actual = lines[0].split(" ", 1)[1].split(" @", 1)[0]
            if expected_name != "*" and actual != expected_name:
                raise InspectError(
                    f"class address 0x{address:x} resolved to {actual!r}, expected {expected_name!r}"
                )
            _, ro, _, _ = resolve_class_ro(macho, macho.pointer_at(pointer(address) + 32))
            method_list = pointer(struct.unpack_from("<Q", ro, 32)[0])
            for requirement in args.require_method:
                if "=" not in requirement:
                    raise InspectError("--require-method requires SELECTOR=TYPE")
                selector, expected_types = requirement.split("=", 1)
                actual_types, imp = find_method(macho, method_list, selector)
                if actual_types != expected_types:
                    raise InspectError(
                        f"{expected_name} {selector}: type encoding {actual_types!r}, "
                        f"expected {expected_types!r}"
                    )
                print(f"  REQUIRED METHOD OK: {selector} types={actual_types} IMP=0x{imp:x}")
            print("\n".join(lines))
            print()
    except (InspectError, OSError, zipfile.BadZipFile) as exc:
        print(f"READ-ONLY OBJC INSPECTION: FAIL — {exc}", file=sys.stderr)
        return 1
    print("READ-ONLY OBJC INSPECTION: COMPLETE (no IPA bytes modified)")
    print("Relative method-list selector resolution should be cross-checked before using any IMP as a hook.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
