import importlib.util
import struct
import sys
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "inspect_arm64_methods.py"
SPEC = importlib.util.spec_from_file_location("arm64_method_inspector", SCRIPT)
INSPECTOR = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = INSPECTOR
SPEC.loader.exec_module(INSPECTOR)


class MemoryImage:
    def __init__(self):
        self.memory = {}
        self.pointer_overrides = {}

    def put(self, address, data):
        for index, byte in enumerate(data):
            self.memory[address + index] = byte

    def read(self, address, size):
        try:
            return bytes(self.memory[address + index] for index in range(size))
        except KeyError as exc:
            raise INSPECTOR.Error(f"unmapped test address 0x{address:x}") from exc

    def u64(self, address):
        return struct.unpack("<Q", self.read(address, 8))[0]

    def pointer_at(self, address):
        return self.pointer_overrides.get(address, self.u64(address))

    def i32(self, address):
        return struct.unpack("<i", self.read(address, 4))[0]

    def string(self, address):
        out = bytearray()
        for index in range(4096):
            value = self.read(address + index, 1)[0]
            if value == 0:
                return out.decode("utf-8")
            out.append(value)
        return "<unterminated>"


class ClassLayoutTests(unittest.TestCase):
    def make_class(self, realized):
        image = MemoryImage()
        cls, rw, ro, name, methods = 0x1000, 0x2000, 0x3000, 0x4000, 0x5000
        image.put(cls, bytes(40))
        image.put(cls + 32, struct.pack("<Q", (rw if realized else ro) | 7))
        if realized:
            image.put(rw + 8, struct.pack("<Q", ro))
        image.put(ro, bytes(72))
        image.put(ro + 24, struct.pack("<Q", name))
        image.put(ro + 32, struct.pack("<Q", methods))
        image.put(name, b"minecraftpeViewControllerBase\\0")
        image.put(methods, struct.pack("<II", 0x8000000C, 1))
        entry = methods + 8
        image.put(entry, struct.pack("<iii", 0x6000 - entry,
                                     0x6100 - (entry + 4),
                                     0x7000 - (entry + 8)))
        image.put(0x6000, struct.pack("<Q", 0x6200))
        image.put(0x6200, b"viewDidLoad\\0")
        image.put(0x6100, b"v16@0:8\\0")
        return image

    def test_resolves_direct_class_ro(self):
        image = self.make_class(False)
        ro, name, methods, layout = INSPECTOR.class_ro(image, 0x1000)
        self.assertEqual((ro, name, methods, layout),
                         (0x3000, "minecraftpeViewControllerBase", 0x5000, "direct"))

    def test_resolves_realized_class_rw_to_ro(self):
        image = self.make_class(True)
        ro, name, methods, layout = INSPECTOR.class_ro(image, 0x1000)
        self.assertEqual((ro, name, methods, layout),
                         (0x3000, "minecraftpeViewControllerBase", 0x5000, "rw+8"))

    def test_class_ro_uses_resolved_chained_pointer(self):
        image = self.make_class(False)
        # The raw slot is deliberately invalid. Only the chained-fixup resolver
        # returns the valid class_ro address, matching the real Mach-O path.
        image.put(0x1020, struct.pack("<Q", 0xDEAD0000))
        image.pointer_overrides[0x1020] = 0x3007
        ro, name, methods, layout = INSPECTOR.class_ro(image, 0x1000)
        self.assertEqual((ro, name, methods, layout),
                         (0x3000, "minecraftpeViewControllerBase", 0x5000, "direct"))

    def test_decodes_methods_after_rw_resolution(self):
        image = self.make_class(True)
        entries = INSPECTOR.methods(image, 0x1000, "minecraftpeViewControllerBase")
        self.assertEqual(entries, [("viewDidLoad", 0x7000)])

    def test_rejects_wrong_expected_class_name(self):
        image = self.make_class(True)
        with self.assertRaises(INSPECTOR.Error):
            INSPECTOR.methods(image, 0x1000, "EAGLView")


if __name__ == "__main__":
    unittest.main()
