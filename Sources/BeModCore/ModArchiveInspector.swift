import Foundation

public struct ModArchiveLimits: Sendable {
    public var maximumArchiveBytes: Int
    public var maximumEntries: Int
    public var maximumEntryBytes: UInt64
    public var maximumTotalUncompressedBytes: UInt64
    public var maximumCompressionRatio: UInt64

    public init(
        maximumArchiveBytes: Int = 128 * 1024 * 1024,
        maximumEntries: Int = 512,
        maximumEntryBytes: UInt64 = 64 * 1024 * 1024,
        maximumTotalUncompressedBytes: UInt64 = 256 * 1024 * 1024,
        maximumCompressionRatio: UInt64 = 200
    ) {
        self.maximumArchiveBytes = maximumArchiveBytes
        self.maximumEntries = maximumEntries
        self.maximumEntryBytes = maximumEntryBytes
        self.maximumTotalUncompressedBytes = maximumTotalUncompressedBytes
        self.maximumCompressionRatio = maximumCompressionRatio
    }
}

public struct ModArchiveEntry: Equatable, Sendable {
    public let path: String
    public let compressedSize: UInt64
    public let uncompressedSize: UInt64
    public let isDirectory: Bool

    public init(path: String, compressedSize: UInt64, uncompressedSize: UInt64, isDirectory: Bool) {
        self.path = path
        self.compressedSize = compressedSize
        self.uncompressedSize = uncompressedSize
        self.isDirectory = isDirectory
    }
}

public enum ModArchiveError: Error, Equatable, Sendable {
    case archiveTooLarge
    case malformedArchive
    case unsupportedZip64OrMultiDisk
    case tooManyEntries
    case invalidPath(String)
    case duplicatePath(String)
    case encryptedEntry(String)
    case unsupportedCompression(String)
    case symbolicLink(String)
    case entryTooLarge(String)
    case totalUncompressedSizeExceeded
    case suspiciousCompressionRatio(String)
}

/// Inspects ZIP central-directory metadata only. It does not extract or execute payloads.
public enum ModArchiveInspector {
    private static let endOfCentralDirectorySignature: UInt32 = 0x06054b50
    private static let centralDirectorySignature: UInt32 = 0x02014b50

    public static func inspect(
        _ data: Data,
        limits: ModArchiveLimits = ModArchiveLimits()
    ) throws -> [ModArchiveEntry] {
        guard data.count <= limits.maximumArchiveBytes else {
            throw ModArchiveError.archiveTooLarge
        }
        guard data.count >= 22 else { throw ModArchiveError.malformedArchive }

        let searchStart = max(0, data.count - 65_557)
        var endOffset: Int?
        if data.count >= 22 {
            for offset in stride(from: data.count - 22, through: searchStart, by: -1) {
                if readUInt32(data, at: offset) == endOfCentralDirectorySignature {
                    let commentLength = Int(readUInt16(data, at: offset + 20))
                    if offset + 22 + commentLength == data.count {
                        endOffset = offset
                        break
                    }
                }
            }
        }
        guard let end = endOffset else { throw ModArchiveError.malformedArchive }

        let diskNumber = readUInt16(data, at: end + 4)
        let centralDisk = readUInt16(data, at: end + 6)
        let entriesOnDisk = readUInt16(data, at: end + 8)
        let totalEntries = readUInt16(data, at: end + 10)
        let centralSize = readUInt32(data, at: end + 12)
        let centralOffset = readUInt32(data, at: end + 16)

        guard diskNumber == 0, centralDisk == 0, entriesOnDisk == totalEntries,
              totalEntries != UInt16.max, centralSize != UInt32.max,
              centralOffset != UInt32.max else {
            throw ModArchiveError.unsupportedZip64OrMultiDisk
        }
        guard Int(totalEntries) <= limits.maximumEntries else {
            throw ModArchiveError.tooManyEntries
        }

        let start = Int(centralOffset)
        let size = Int(centralSize)
        guard start >= 0, size >= 0, start <= end, size <= end - start else {
            throw ModArchiveError.malformedArchive
        }

        var cursor = start
        let centralEnd = start + size
        var entries: [ModArchiveEntry] = []
        var seen = Set<String>()
        var totalUncompressed: UInt64 = 0

        for _ in 0..<Int(totalEntries) {
            guard cursor <= centralEnd - 46,
                  readUInt32(data, at: cursor) == centralDirectorySignature else {
                throw ModArchiveError.malformedArchive
            }

            let flags = readUInt16(data, at: cursor + 8)
            let method = readUInt16(data, at: cursor + 10)
            let compressed = UInt64(readUInt32(data, at: cursor + 20))
            let uncompressed = UInt64(readUInt32(data, at: cursor + 24))
            let nameLength = Int(readUInt16(data, at: cursor + 28))
            let extraLength = Int(readUInt16(data, at: cursor + 30))
            let commentLength = Int(readUInt16(data, at: cursor + 32))
            let diskStart = readUInt16(data, at: cursor + 34)
            let externalAttributes = readUInt32(data, at: cursor + 38)
            let recordLength = 46 + nameLength + extraLength + commentLength

            guard recordLength >= 46, recordLength <= centralEnd - cursor,
                  diskStart == 0 else {
                throw ModArchiveError.malformedArchive
            }

            let nameData = data.subdata(in: (cursor + 46)..<(cursor + 46 + nameLength))
            guard let rawName = String(data: nameData, encoding: .utf8),
                  !rawName.isEmpty else {
                throw ModArchiveError.malformedArchive
            }
            let path = try validatePath(rawName)
            let isDirectory = rawName.hasSuffix("/")

            guard seen.insert(path).inserted else {
                throw ModArchiveError.duplicatePath(path)
            }
            guard flags & 0x0001 == 0 else {
                throw ModArchiveError.encryptedEntry(path)
            }
            guard method == 0 || method == 8 else {
                throw ModArchiveError.unsupportedCompression(path)
            }

            let unixMode = (externalAttributes >> 16) & 0xF000
            guard unixMode != 0xA000 else {
                throw ModArchiveError.symbolicLink(path)
            }
            guard uncompressed <= limits.maximumEntryBytes else {
                throw ModArchiveError.entryTooLarge(path)
            }
            guard uncompressed <= limits.maximumTotalUncompressedBytes,
                  totalUncompressed <= limits.maximumTotalUncompressedBytes - uncompressed else {
                throw ModArchiveError.totalUncompressedSizeExceeded
            }
            totalUncompressed += uncompressed

            if uncompressed > 0 {
                guard compressed > 0 else {
                    throw ModArchiveError.suspiciousCompressionRatio(path)
                }
                let quotient = uncompressed / compressed
                let remainder = uncompressed % compressed
                guard quotient < limits.maximumCompressionRatio
                    || (quotient == limits.maximumCompressionRatio && remainder == 0) else {
                    throw ModArchiveError.suspiciousCompressionRatio(path)
                }
            }

            entries.append(ModArchiveEntry(
                path: path,
                compressedSize: compressed,
                uncompressedSize: uncompressed,
                isDirectory: isDirectory
            ))
            cursor += recordLength
        }

        guard cursor == centralEnd else { throw ModArchiveError.malformedArchive }
        return entries
    }

    private static func validatePath(_ raw: String) throws -> String {
        guard !raw.contains("\\"),
              !raw.contains("\0"),
              !raw.hasPrefix("/"),
              !raw.hasPrefix("~"),
              !(raw.count >= 2 && raw[raw.index(after: raw.startIndex)] == ":") else {
            throw ModArchiveError.invalidPath(raw)
        }

        let components = raw.split(separator: "/", omittingEmptySubsequences: false)
        let meaningful = raw.hasSuffix("/") ? Array(components.dropLast()) : Array(components)
        guard !meaningful.isEmpty,
              !meaningful.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
            throw ModArchiveError.invalidPath(raw)
        }
        return raw.hasSuffix("/") ? String(raw.dropLast()) : raw
    }

    private static func readUInt16(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
