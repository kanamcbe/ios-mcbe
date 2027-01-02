import importlib.util
import struct
import sys
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "inspect_objc_class_metadata.py"
SPEC = importlib.util.spec_from_file_location("objc_inspector", SCRIPT)
INSPECTOR = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = INSPECTOR
SPEC.loader.exec_module(INSPECTOR)


class MemoryImage:
    def __init__(self):
        self.memory = {}
        self.chained_pointers = {}

    def put(self, address, data):
        for index, byte in enumerate(data):
            self.memory[address + index] = byte

    def read(self, address, size):
        try:
            return bytes(self.memory[address + index] for index in range(size))
        except KeyError as exc:
            raise INSPECTOR.InspectError(f"unmapped test address 0x{address:x}") from exc

    def pointer_at(self, address):
        if address in self.chained_pointers:
            return self.chained_pointers[address]
        return self.u64(address)

    def i32(self, address):
        return struct.unpack("<i", self.read(address, 4))[0]

    def u64(self, address):
        return struct.unpack("<Q", self.read(address, 8))[0]

    def cstring(self, address, limit=4096):
        out = bytearray()
        for index in range(limit):
            value = self.read(address + index, 1)[0]
            if value == 0:
                return out.decode("utf-8")
            out.append(value)
        raise INSPECTOR.InspectError("unterminated test string")


class RelativeMethodListTests(unittest.TestCase):
    def test_decodes_dyld_chained_ptr64_rebase(self):
        raw = 0x123456789 | (0xAB << 36) | (3 << 51)
        target, next_delta, bind = INSPECTOR.decode_chained_ptr64(raw)
        self.assertEqual(target, 0xAB00000123456789)
        self.assertEqual(next_delta, 3)
        self.assertFalse(bind)

    def test_skips_dyld_chained_ptr64_bind(self):
        target, next_delta, bind = INSPECTOR.decode_chained_ptr64((1 << 63) | (2 << 51) | 7)
        self.assertIsNone(target)
        self.assertEqual(next_delta, 2)
        self.assertTrue(bind)

    def test_parses_chained_fixups_and_resolves_vm_pointer(self):
        data = bytearray(0x500)
        struct.pack_into(
            "<IiiIIIII", data, 0, INSPECTOR.MH_MAGIC_64,
            INSPECTOR.CPU_TYPE_ARM64, 0, 2, 2, 88, 0, 0
        )
        struct.pack_into(
            "<II16sQQQQiiII", data, 32, INSPECTOR.LC_SEGMENT_64, 72,
            b"__DATA_CONST", 0x100000000, 0x1000, 0x200, 0x200,
            3, 3, 0, 0
        )
        struct.pack_into(
            "<IIII", data, 104, INSPECTOR.LC_DYLD_CHAINED_FIXUPS,
            16, 0x400, 60
        )
        struct.pack_into("<7I", data, 0x400, 0, 28, 0, 0, 0, 0, 0)
        struct.pack_into("<II", data, 0x41C, 1, 8)
        struct.pack_into("<IHHQIH", data, 0x424, 24, 0x1000, 2, 0, 0, 1)
        struct.pack_into("<H", data, 0x43A, 0x10)
        struct.pack_into("<Q", data, 0x210, 0x100000080)
        macho = INSPECTOR.MachO(bytes(data))
        self.assertEqual(macho.pointer_at(0x100000010), 0x100000080)

    def test_strips_high_pointer_authentication_bits(self):
        self.assertEqual(INSPECTOR.pointer(0x1000011212E3E0), 0x11212E3E0)

    def test_preserves_unaligned_low_address_bits(self):
        self.assertEqual(INSPECTOR.pointer(0xABCD000000001237), 0x1237)

    def test_clears_flags_only_for_objc_class_data_pointer(self):
        self.assertEqual(INSPECTOR.objc_data_pointer(0xABCD000001234567), 0x1234560)
        self.assertEqual(INSPECTOR.pointer(0xABCD000001234567), 0x1234567)

    def test_resolves_realized_class_rw_to_class_ro(self):
        image = MemoryImage()
        class_address, rw_address, ro_address = 0x1000, 0x2000, 0x3000
        name_address, methods_address = 0x4000, 0x5000
        image.put(class_address, bytes(40))
        image.put(class_address + 32, struct.pack("<Q", rw_address | 7))
        image.put(rw_address + 8, struct.pack("<Q", ro_address))
        image.put(ro_address, bytes(72))
        image.put(ro_address + 24, struct.pack("<Q", name_address))
        image.put(ro_address + 32, struct.pack("<Q", methods_address))
        image.put(name_address, b"minecraftpeViewControllerBase\0")
        image.put(methods_address, struct.pack("<II", 0x8000000C, 0))
        resolved, ro, name, layout = INSPECTOR.resolve_class_ro(
            image, image.u64(class_address + 32)
        )
        self.assertEqual(resolved, ro_address)
        self.assertEqual(name, "minecraftpeViewControllerBase")
        self.assertEqual(layout, "rw+8")

    def test_discovers_class_from_objc_classlist(self):
        image = MemoryImage()
        image.sections = [INSPECTOR.Section("__DATA_CONST", "__objc_classlist", 0x9000, 8)]
        class_address, ro_address, name_address = 0x1000, 0x3000, 0x4000
        image.put(0x9000, struct.pack("<Q", class_address))
        image.put(class_address + 32, struct.pack("<Q", ro_address))
        image.put(ro_address, bytes(72))
        image.put(ro_address + 24, struct.pack("<Q", name_address))
        image.put(name_address, b"minecraftpeViewControllerBase\0")
        self.assertEqual(
            INSPECTOR.find_class_addresses(image, "minecraftpeViewControllerBase"),
            [class_address],
        )

    def test_discovers_class_through_chained_classlist_pointer(self):
        image = MemoryImage()
        image.sections = [INSPECTOR.Section("__DATA_CONST", "__objc_classlist", 0x9000, 8)]
        class_address, ro_address, name_address = 0x1000, 0x3000, 0x4000
        image.put(0x9000, struct.pack("<Q", 0xDEADBEEF))
        image.chained_pointers[0x9000] = class_address
        image.put(class_address + 32, struct.pack("<Q", ro_address))
        image.put(ro_address, bytes(72))
        image.put(ro_address + 24, struct.pack("<Q", name_address))
        image.put(name_address, b"minecraftpeViewControllerBase\\0")
        self.assertEqual(
            INSPECTOR.find_class_addresses(image, "minecraftpeViewControllerBase"),
            [class_address],
        )

    def test_decodes_direct_relative_selector_and_imp(self):
        image = MemoryImage()
        base = 0x1000
        entry = base + 8
        image.put(base, struct.pack("<II", 0xC000000C, 1))
        image.put(entry, struct.pack("<iii", 0x1100 - entry,
                                     0x1120 - (entry + 4),
                                     0x2000 - (entry + 8)))
        image.put(0x1100, b"viewDidLoad\0")
        image.put(0x1120, b"v16@0:8\0")
        lines = INSPECTOR.describe_methods(image, base, "instance methods")
        self.assertIn("viewDidLoad", lines[1])
        self.assertIn("IMP=0x2000", lines[1])
        self.assertIn("types=v16@0:8", lines[1])

    def test_finds_exact_method_and_type_encoding(self):
        image = MemoryImage()
        base, entry = 0x6000, 0x6008
        image.put(base, struct.pack("<II", 0xC000000C, 1))
        image.put(entry, struct.pack("<iii", 0x6100 - entry,
                                     0x6120 - (entry + 4),
                                     0x7000 - (entry + 8)))
        image.put(0x6100, b"viewDidLoad\0")
        image.put(0x6120, b"v16@0:8\0")
        types, imp = INSPECTOR.find_method(image, base, "viewDidLoad")
        self.assertEqual(types, "v16@0:8")
        self.assertEqual(imp, 0x7000)

    def test_rejects_missing_required_method(self):
        image = MemoryImage()
        base = 0x8000
        image.put(base, struct.pack("<II", 0xC000000C, 0))
        with self.assertRaisesRegex(INSPECTOR.InspectError, "required selector not found"):
            INSPECTOR.find_method(image, base, "viewDidLoad")

    def test_decodes_indirect_relative_selector_reference(self):
        image = MemoryImage()
        base = 0x3000
        entry = base + 8
        image.put(base, struct.pack("<II", 0x8000000C, 1))
        image.put(entry, struct.pack("<iii", 0x3100 - entry,
                                     0x3120 - (entry + 4),
                                     0x4000 - (entry + 8)))
        image.put(0x3100, struct.pack("<Q", 0x3200))
        image.put(0x3200, b"loadView\0")
        image.put(0x3120, b"v16@0:8\0")
        lines = INSPECTOR.describe_methods(image, base, "instance methods")
        self.assertIn("loadView", lines[1])
        self.assertIn("IMP=0x4000", lines[1])

    def test_decodes_ivar_type_and_offset(self):
        image = MemoryImage()
        base = 0x5000
        image.put(base, struct.pack("<II", 32, 1))
        image.put(base + 8, struct.pack("<QQQII", 0x5100, 0x5200, 0x5300, 3, 8))
        image.put(0x5100, struct.pack("<i", 0xB0))
        image.put(0x5200, b"_pointerView\0")
        image.put(0x5300, b'@"UIView"\0')
        lines = INSPECTOR.describe_ivars(image, base)
        self.assertIn("_pointerView", lines[1])
        self.assertIn("offset=176", lines[1])


if __name__ == "__main__":
    unittest.main()
