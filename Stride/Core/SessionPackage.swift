import Foundation
#if canImport(zlib)
import zlib
#elseif canImport(CZlib)
import CZlib
#endif

struct PackageAudio: Codable {
    var id: UUID
    var name: String
    var path: String
}

struct SessionPackageManifest: Codable {
    var schemaVersion: Int
    var packageType: String
    var packageID: UUID
    var session: PlannedSession
    var audio: [PackageAudio]

    func validated() throws -> SessionPackageManifest {
        guard schemaVersion == 1, packageType == "stride.session" else {
            throw PlanError.invalid("This is not a Coach Oli session package version 1.")
        }
        _ = try PlanEnvelope(schemaVersion: 1, sessions: [session]).validated()
        guard audio.count <= 80, Set(audio.map(\.id)).count == audio.count,
              Set(audio.map(\.path)).count == audio.count else { throw PlanError.invalid("Audio IDs and paths must be unique (80 files maximum).") }
        if let path = session.briefingPackagePath, !audio.contains(where: { $0.path == path }) {
            throw PlanError.invalid("briefingAudio must refer to a file listed in the package audio array.")
        }
        let ids = Set(audio.map(\.id))
        for block in session.blocks {
            if let id = block.audioID, !ids.contains(id) { throw PlanError.invalid("Every interval audioID must be listed in the package audio array.") }
        }
        let extensions = Set(["mp3", "m4a", "wav", "caf", "aiff", "aif"])
        for item in audio {
            guard !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  item.path.hasPrefix("audio/"), SafeZIP.safePath(item.path),
                  extensions.contains((item.path as NSString).pathExtension.lowercased()) else {
                throw PlanError.invalid("Audio needs a name and a supported file under audio/.")
            }
        }
        return self
    }
}

/// Reads bounded, single-disk ZIPs (store/deflate), validating paths, sizes and CRC.
/// ZIP64, encrypted archives and symlinks are intentionally unsupported.
struct SafeZIP {
    struct Entry {
        let path: String
        let method: UInt16
        let flags: UInt16
        let crc: UInt32
        let compressed: Int
        let expanded: Int
        let offset: Int
    }
    private let bytes: Data
    private let directoryStart: Int
    let entries: [String: Entry]
    static let maxArchive = 200_000_000
    static let maxExpanded = 300_000_000

    static func safePath(_ path: String) -> Bool {
        guard !path.isEmpty, path.utf8.count <= 240, !path.hasPrefix("/"),
              path.unicodeScalars.allSatisfy({ scalar in
                  (65...90).contains(scalar.value) || (97...122).contains(scalar.value) ||
                  (48...57).contains(scalar.value) || "-._/".unicodeScalars.contains(scalar)
              }) else { return false }
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        return components.enumerated().allSatisfy { index, part in
            part != "." && part != ".." && (!part.isEmpty || index == components.count - 1)
        }
    }

    init(data: Data) throws {
        guard data.count >= 22, data.count <= Self.maxArchive else { throw PlanError.invalid("ZIP must be smaller than 200 MB and contain a valid archive.") }
        bytes = data
        var end: Int?
        for offset in stride(from: data.count - 22, through: max(0, data.count - 65557), by: -1) {
            if try Self.u32(data, offset) == 0x06054b50,
               offset + 22 + Int(try Self.u16(data, offset + 20)) == data.count { end = offset; break }
        }
        guard let end else { throw PlanError.invalid("ZIP directory is missing or damaged.") }
        let count = Int(try Self.u16(data, end + 10))
        let directoryOffset = Int(try Self.u32(data, end + 16))
        let directorySize = Int(try Self.u32(data, end + 12))
        directoryStart = directoryOffset
        guard try Self.u16(data, end + 4) == 0, try Self.u16(data, end + 6) == 0,
              Int(try Self.u16(data, end + 8)) == count, count > 0, count <= 100,
              directoryOffset + directorySize == end else { throw PlanError.invalid("Use a standard single-disk ZIP with at most 100 entries; ZIP64 is unsupported.") }
        var cursor = directoryOffset
        var result: [String: Entry] = [:]
        var total = 0
        for _ in 0..<count {
            guard try Self.u32(data, cursor) == 0x02014b50, cursor + 46 <= end else { throw PlanError.invalid("Invalid ZIP central directory.") }
            let nameCount = Int(try Self.u16(data, cursor + 28))
            let extraCount = Int(try Self.u16(data, cursor + 30))
            let commentCount = Int(try Self.u16(data, cursor + 32))
            guard cursor + 46 + nameCount + extraCount + commentCount <= end,
                  let path = String(data: data.subdata(in: cursor+46..<cursor+46+nameCount), encoding: .utf8),
                  Self.safePath(path), result[path] == nil else { throw PlanError.invalid("Unsafe, duplicate or unsupported ZIP filename. Use simple ASCII paths.") }
            let flags = try Self.u16(data, cursor + 8)
            let method = try Self.u16(data, cursor + 10)
            let mode = (try Self.u32(data, cursor + 38) >> 16) & 0xf000
            guard flags & 1 == 0, (method == 0 || method == 8),
                  (mode == 0 || mode == 0x8000 || mode == 0x4000),
                  try Self.u16(data, cursor + 34) == 0 else { throw PlanError.invalid("Encrypted ZIPs, symlinks and unsupported compression are not allowed.") }
            let packed = Int(try Self.u32(data, cursor + 20))
            let expanded = Int(try Self.u32(data, cursor + 24))
            let localOffset = Int(try Self.u32(data, cursor + 42))
            guard packed <= Self.maxArchive, expanded <= 100_000_000, localOffset < directoryOffset else {
                throw PlanError.invalid("A ZIP entry is too large or has an invalid offset (100 MB per file).")
            }
            total += expanded
            guard total <= Self.maxExpanded else { throw PlanError.invalid("Expanded ZIP exceeds 300 MB.") }
            result[path] = Entry(path: path, method: method, flags: flags,
                                 crc: try Self.u32(data, cursor + 16), compressed: packed,
                                 expanded: expanded, offset: localOffset)
            cursor += 46 + nameCount + extraCount + commentCount
        }
        guard cursor == end else { throw PlanError.invalid("ZIP directory size mismatch.") }
        entries = result
    }

    func extract(_ path: String, limit: Int) throws -> Data {
        guard let entry = entries[path], entry.expanded <= limit, !path.hasSuffix("/") else { throw PlanError.invalid("Missing or oversized file: \(path)") }
        let offset = entry.offset
        guard try Self.u32(bytes, offset) == 0x04034b50,
              try Self.u16(bytes, offset + 8) == entry.method,
              try Self.u16(bytes, offset + 6) == entry.flags else { throw PlanError.invalid("ZIP header mismatch.") }
        let length = Int(try Self.u16(bytes, offset + 26))
        let extra = Int(try Self.u16(bytes, offset + 28))
        let start = offset + 30 + length + extra
        guard start + entry.compressed <= directoryStart,
              let localName = String(data: try Self.slice(bytes, offset + 30, length), encoding: .utf8), localName == path else {
            throw PlanError.invalid("ZIP entry is truncated or has inconsistent paths.")
        }
        let input = try Self.slice(bytes, start, entry.compressed)
        let output: Data
        if entry.method == 0 { output = input }
        else {
            var stream = z_stream()
            guard inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
                throw PlanError.invalid("Couldn’t initialize ZIP decompression.")
            }
            defer { inflateEnd(&stream) }
            var inflated = Data(count: max(1, entry.expanded))
            let status: Int32 = input.withUnsafeBytes { source in
                inflated.withUnsafeMutableBytes { destination in
                    stream.next_in = UnsafeMutablePointer<Bytef>(mutating: source.bindMemory(to: Bytef.self).baseAddress)
                    stream.avail_in = uInt(input.count)
                    stream.next_out = destination.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(destination.count)
                    return inflate(&stream, Z_FINISH)
                }
            }
            guard status == Z_STREAM_END, Int(stream.total_out) == entry.expanded, Int(stream.total_in) == entry.compressed else {
                throw PlanError.invalid("ZIP decompression failed or output size is inconsistent.")
            }
            output = Data(inflated.prefix(entry.expanded))
        }
        let checksum: uLong = output.withUnsafeBytes { buffer in crc32(0, buffer.bindMemory(to: Bytef.self).baseAddress, uInt(output.count)) }
        guard output.count == entry.expanded, UInt32(checksum) == entry.crc else { throw PlanError.invalid("ZIP integrity check failed for \(path).") }
        return output
    }

    private static func slice(_ data: Data, _ offset: Int, _ count: Int) throws -> Data {
        guard offset >= 0, count >= 0, offset <= data.count, count <= data.count - offset else { throw PlanError.invalid("Truncated ZIP.") }
        return data.subdata(in: offset..<offset+count)
    }
    private static func u16(_ data: Data, _ offset: Int) throws -> UInt16 {
        guard offset >= 0, offset <= data.count - 2 else { throw PlanError.invalid("Truncated ZIP header.") }
        return UInt16(data[offset]) | UInt16(data[offset+1]) << 8
    }
    private static func u32(_ data: Data, _ offset: Int) throws -> UInt32 {
        guard offset >= 0, offset <= data.count - 4 else { throw PlanError.invalid("Truncated ZIP header.") }
        return UInt32(data[offset]) | UInt32(data[offset+1]) << 8 | UInt32(data[offset+2]) << 16 | UInt32(data[offset+3]) << 24
    }
}
