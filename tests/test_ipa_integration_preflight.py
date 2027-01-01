import importlib.util
import struct
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "ipa-integration-preflight.py"
SPEC = importlib.util.spec_from_file_location("ipa_preflight", SCRIPT)
PREFLIGHT = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PREFLIGHT)


def command(cmd, payload=b""):
    size = 8 + len(payload)
    return struct.pack("<II", cmd, size) + payload


def make_macho(cpu=PREFLIGHT.CPU_TYPE_ARM64, filetype=PREFLIGHT.MH_DYLIB):
    uuid = bytes.fromhex("2420a3688c38342dbb2973dddf3b0d73")
    uuid_cmd = command(0x1B, uuid)
    name = b"@rpath/BeModBootstrap.framework/BeModBootstrap\\0"
    dylib_payload = struct.pack("<IIII", 24, 0x10000, 0x10000, 0x10000) + name
    id_cmd = command(PREFLIGHT.LC_ID_DYLIB, dylib_payload)
    path = b"@executable_path/Frameworks\\0"
    rpath_cmd = command(PREFLIGHT.LC_RPATH, struct.pack("<I", 12) + path)
    build_cmd = command(
        PREFLIGHT.LC_BUILD_VERSION,
        struct.pack("<IIII", PREFLIGHT.PLATFORM_IOS, 0x00100000, 0x00120000, 0),
    )
    commands = uuid_cmd + id_cmd + rpath_cmd + build_cmd
    header = struct.pack(
        "<IiiIIIII", 0xFEEDFACF, cpu, 0, filetype, 4, len(commands), 0, 0
    )
    return header + commands


class MachOParserTests(unittest.TestCase):
    def test_parses_arm64_dylib_identity_and_rpath(self):
        result = PREFLIGHT.parse_macho(make_macho(), "fixture")
        self.assertEqual(result["cpu"], PREFLIGHT.CPU_TYPE_ARM64)
        self.assertEqual(result["filetype"], PREFLIGHT.MH_DYLIB)
        self.assertEqual(result["ids"], [PREFLIGHT.EXPECTED_INSTALL_NAME])
        self.assertEqual(result["rpaths"], ["@executable_path/Frameworks"])
        self.assertEqual(result["uuids"], ["2420a368-8c38-342d-bb29-73dddf3b0d73"])
        self.assertEqual(result["platforms"][0]["platform"], PREFLIGHT.PLATFORM_IOS)

    def test_rejects_wrong_architecture(self):
        with self.assertRaises(PREFLIGHT.PreflightError):
            PREFLIGHT.parse_macho(make_macho(cpu=0x01000007), "fixture")

    def test_rejects_truncated_header(self):
        with self.assertRaises(PREFLIGHT.PreflightError):
            PREFLIGHT.parse_macho(b"short", "fixture")

    def test_rejects_invalid_load_command_size(self):
        data = struct.pack("<IiiIIIII", 0xFEEDFACF, PREFLIGHT.CPU_TYPE_ARM64, 0, 6, 1, 8, 0, 0)
        data += struct.pack("<II", 0, 0)
        with self.assertRaises(PREFLIGHT.PreflightError):
            PREFLIGHT.parse_macho(data, "fixture")


if __name__ == "__main__":
    unittest.main()
