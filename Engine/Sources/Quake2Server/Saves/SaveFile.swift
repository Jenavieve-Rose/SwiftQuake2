// SPDX-License-Identifier: GPL-2.0-or-later
// The checks that id's ReadGame and ReadLevel of game/g_save.c made of the date and of an address in the program.
import Compression
import CryptoKit
import Foundation
import Quake2Foundation

/// The form of the port's files of saved games: a header that can be checked, and a value behind it.
///
/// The header holds a mark, the version of the format, a digest of the rest, and the name of the game. The value is
/// JSON, packed with LZFSE, in which every kind of action has its name. So a file stays good when the program changes,
/// and one that is cut off, damaged or from elsewhere is refused before anything of it is used.
///
/// A binary property list would be no good: it keeps equal numbers once, and so makes 0 of −0, which a game that goes
/// on from a file must not notice.
///
/// ```swift
/// let bytes = try SaveFile.bytes(of: level, game: "baseq2")
/// let level = try SaveFile.value(SavedLevel.self, in: bytes, game: "baseq2")
/// ```
enum SaveFile {
    /// The version that this program writes, and the only one it reads.
    static let version: UInt32 = 1

    /// What every file begins with.
    private static let mark = Array("SQ2SAVE\n".utf8)

    /// The size of the digest, which is SHA-256.
    private static let digestSize = SHA256.byteCount

    /// The most bytes that a file can unpack to, many times what the largest level needs.
    ///
    /// Without it, a small file could be made to fill the memory.
    static let sizeLimit = 64 << 20

    /// How a file writes infinity, for which JSON has no number.
    private static let infinity = "inf"

    /// How a file writes the result of an impossible sum, for which JSON has no number.
    private static let notANumber = "nan"

    /// Returns a file.
    ///
    /// - Parameters:
    ///   - value: What to keep.
    ///   - game: The name of the game's folder.
    /// - Returns: The file's bytes.
    /// - Throws: `EncodingError` if the value can't be written.
    static func bytes(of value: some Encodable, game: String) throws -> [UInt8] {
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: infinity, negativeInfinity: "-" + infinity, nan: notANumber)
        var content = HeaderBytes.name(game)
        content += try packed(try encoder.encode(value))
        return mark + HeaderBytes.integer(version) + SHA256.hash(data: content) + content
    }

    /// Returns what a file holds.
    ///
    /// - Parameters:
    ///   - type: The type of the value.
    ///   - bytes: The file's bytes.
    ///   - game: The name of the game's folder.
    /// - Returns: The value.
    /// - Throws: ``SaveFileError``, which says why the file can't be used.
    static func value<Value: Decodable>(
        _ type: Value.Type, in bytes: [UInt8], game: String
    ) throws(SaveFileError) -> Value {
        var reader = BinaryReader(bytes, file: "save")
        do {
            guard try reader.readBytes(mark.count).elementsEqual(mark) else { throw SaveFileError.unknownKind }
            let version = try reader.readInteger(as: UInt32.self)
            guard version == Self.version else { throw SaveFileError.otherVersion(version) }
            let digest = try reader.readBytes(digestSize)
            let content = Array(try reader.readBytes(reader.remainingCount))
            guard SHA256.hash(data: content).elementsEqual(digest) else { throw SaveFileError.damaged }
            reader = BinaryReader(content, file: "save")
            let name = String(
                decoding: try reader.readBytes(Int(try reader.readInteger(as: UInt8.self))), as: UTF8.self)
            guard name == game else { throw SaveFileError.otherGame(name) }
            let decoder = JSONDecoder()
            decoder.nonConformingFloatDecodingStrategy = .convertFromString(
                positiveInfinity: infinity, negativeInfinity: "-" + infinity, nan: notANumber)
            return try decoder.decode(type, from: try unpacked(Data(try reader.readBytes(reader.remainingCount))))
        } catch let error as SaveFileError {
            throw error
        } catch {
            throw .damaged
        }
    }

    /// Packs some bytes.
    ///
    /// - Parameter data: The bytes.
    /// - Returns: The packed ones.
    /// - Throws: `FilterError` if they can't be packed.
    static func packed(_ data: Data) throws -> Data {
        var result = Data()
        let filter = try OutputFilter(.compress, using: .lzfse) { if let part = $0 { result.append(part) } }
        try filter.write(data)
        try filter.finalize()
        return result
    }

    /// Unpacks some bytes.
    ///
    /// - Parameter data: The packed bytes.
    /// - Returns: The bytes.
    /// - Throws: `FilterError` if they aren't packed ones, or ``SaveFileError/damaged`` if there are too many.
    private static func unpacked(_ data: Data) throws -> Data {
        var rest = data[...]
        let filter = try InputFilter(.decompress, using: .lzfse) { count in
            defer { rest = rest.dropFirst(count) }
            return rest.isEmpty ? nil : Data(rest.prefix(count))
        }
        var result = Data()
        while let part = try filter.readData(ofLength: 1 << 16), !part.isEmpty {
            result.append(part)
            guard result.count <= sizeLimit else { throw SaveFileError.damaged }
        }
        return result
    }
}

/// The small parts of a saved game's header.
private enum HeaderBytes {
    /// Returns an integer, its lowest byte first.
    ///
    /// - Parameter value: The integer.
    /// - Returns: Its four bytes.
    static func integer(_ value: UInt32) -> [UInt8] {
        (0..<4).map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
    }

    /// Returns a name behind its length.
    ///
    /// - Parameter text: The name, of which 255 bytes count.
    /// - Returns: The bytes.
    static func name(_ text: String) -> [UInt8] {
        let bytes = text.utf8.prefix(255)
        return [UInt8(bytes.count)] + bytes
    }
}

/// Why a file of a saved game can't be used.
///
/// ```swift
/// engine.log("save1: \(SaveFileError.damaged)\n")
/// ```
enum SaveFileError: Error, Hashable, CustomStringConvertible {
    /// It is something else, such as a saved game of id's program.
    case unknownKind

    /// Another version of this program wrote it.
    case otherVersion(UInt32)

    /// It belongs to another game, whose folder has this name.
    case otherGame(String)

    /// It is cut off or changed, or holds what can't be.
    case damaged

    /// The disk refused.
    case disk(String)

    /// The error as the end of a sentence for the console.
    var description: String {
        switch self {
        case .unknownKind: "it is not a saved game of this program"
        case .otherVersion(let version): "it has version \(version), and this program reads version \(SaveFile.version)"
        case .otherGame(let name): "it belongs to the game \(name.isEmpty ? "baseq2" : name)"
        case .damaged: "it is damaged"
        case .disk(let reason): reason
        }
    }
}
