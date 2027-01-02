import XCTest
@testable import BeModCore

final class ModArchiveInspectorTests: XCTestCase {
    func testInspectsSimpleStoredEntry() throws {
        let archive = makeZip(entries: [Entry(name: "manifest.json", dataSize: 12, compressedSize: 12)])
        let result = try ModArchiveInspector.inspect(archive)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].path, "manifest.json")
        XCTAssertFalse(result[0].isDirectory)
        XCTAssertEqual(result[0].uncompressedSize, 12)
    }

    func testRejectsPathTraversal() {
        let archive = makeZip(entries: [Entry(name: "../escape", dataSize: 1, compressedSize: 1)])
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive)) {
            XCTAssertEqual($0 as? ModArchiveError, .invalidPath("../escape"))
        }
    }

    func testRejectsAbsoluteAndBackslashPaths() {
        for path in ["/rooted", "folder\\escape"] {
            let archive = makeZip(entries: [Entry(name: path, dataSize: 1, compressedSize: 1)])
            XCTAssertThrowsError(try ModArchiveInspector.inspect(archive))
        }
    }

    func testRejectsEncryptedEntries() {
        let archive = makeZip(entries: [Entry(name: "payload.bin", dataSize: 1, compressedSize: 1, flags: 1)])
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive)) {
            XCTAssertEqual($0 as? ModArchiveError, .encryptedEntry("payload.bin"))
        }
    }

    func testRejectsExcessiveEntrySize() {
        let archive = makeZip(entries: [Entry(name: "large.bin", dataSize: 100, compressedSize: 10)])
        let limits = ModArchiveLimits(maximumEntryBytes: 50)
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive, limits: limits)) {
            XCTAssertEqual($0 as? ModArchiveError, .entryTooLarge("large.bin"))
        }
    }

    func testRejectsSuspiciousCompressionRatio() {
        let archive = makeZip(entries: [Entry(name: "bomb.bin", dataSize: 10_000, compressedSize: 1)])
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive)) {
            XCTAssertEqual($0 as? ModArchiveError, .suspiciousCompressionRatio("bomb.bin"))
        }
    }

    func testRejectsFractionalCompressionRatioAboveLimit() {
        let archive = makeZip(entries: [Entry(name: "ratio.bin", dataSize: 201, compressedSize: 1)])
        let limits = ModArchiveLimits(maximumCompressionRatio: 200)
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive, limits: limits)) {
            XCTAssertEqual($0 as? ModArchiveError, .suspiciousCompressionRatio("ratio.bin"))
        }
    }

    func testRejectsTotalUncompressedSizeAboveLimit() {
        let archive = makeZip(entries: [
            Entry(name: "one.bin", dataSize: 6, compressedSize: 6),
            Entry(name: "two.bin", dataSize: 6, compressedSize: 6)
        ])
        let limits = ModArchiveLimits(maximumTotalUncompressedBytes: 10)
        XCTAssertThrowsError(try ModArchiveInspector.inspect(archive, limits: limits)) {
            XCTAssertEqual($0 as? ModArchiveError, .totalUncompressedSizeExceeded)
        }
    }

    func testRejectsDuplicatePaths() {
        let entries = [
            Entry(name: "same.txt", dataSize: 1, compressedSize: 1),
            Entry(name: "same.txt", dataSize: 1, compressedSize: 1)
        ]
        XCTAssertThrowsError(try ModArchiveInspector.inspect(makeZip(entries: entries))) {
            XCTAssertEqual($0 as? ModArchiveError, .duplicatePath("same.txt"))
        }
    }

    func testRejectsMalformedArchive() {
        XCTAssertThrowsError(try ModArchiveInspector.inspect(Data(repeating: 0, count: 40))) {
            XCTAssertEqual($0 as? ModArchiveError, .malformedArchive)
        }
    }

    private struct Entry {
        let name: String
        let dataSize: UInt32
        let compressedSize: UInt32
        var flags: UInt16 = 0
    }

    private func makeZip(entries: [Entry]) -> Data {
        var data = Data()
        var central = Data()

        for entry in entries {
            let name = Data(entry.name.utf8)
            data.appendLE(UInt32(0x04034b50))
            data.appendLE(UInt16(20))
            data.appendLE(entry.flags)
            data.appendLE(UInt16(0))
            data.appendLE(UInt16(0))
            data.appendLE(UInt16(0))
            data.appendLE(UInt32(0))
            data.appendLE(entry.compressedSize)
            data.appendLE(entry.dataSize)
            data.appendLE(UInt16(name.count))
            data.appendLE(UInt16(0))
            data.append(name)
            data.append(Data(repeating: 0, count: Int(entry.compressedSize)))

            central.appendLE(UInt32(0x02014b50))
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(20))
            central.appendLE(entry.flags)
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt32(0))
            central.appendLE(entry.compressedSize)
            central.appendLE(entry.dataSize)
            central.appendLE(UInt16(name.count))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt32(0))
            central.appendLE(UInt32(0))
            central.append(name)
        }

        let centralOffset = UInt32(data.count)
        data.append(central)
        data.appendLE(UInt32(0x06054b50))
        data.appendLE(UInt16(0))
        data.appendLE(UInt16(0))
        data.appendLE(UInt16(entries.count))
        data.appendLE(UInt16(entries.count))
        data.appendLE(UInt32(central.count))
        data.appendLE(centralOffset)
        data.appendLE(UInt16(0))
        return data
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { append(contentsOf: $0) }
    }
}
