// SPDX-License-Identifier: GPL-2.0-or-later
// dmdl_t of id's qcommon/qfiles.h, and the checks of Mod_LoadAliasModel in ref_soft/r_model.c.
import Quake2Foundation

/// The numbers at the start of a model's file.
struct MD2Header {
    /// A part of the file with records of one kind.
    struct Part {
        /// What the records are, for errors.
        let name: String

        /// Where the first one starts.
        let offset: Int

        /// The number of records.
        let count: Int

        /// The size of a record in bytes.
        let recordSize: Int

        /// Returns a reader for the part.
        ///
        /// - Parameter file: A reader for the whole file.
        /// - Returns: The reader at the first record.
        /// - Throws: `MalformedDataError` if the part doesn't lie within the file.
        func reader(in file: BinaryReader) throws(MalformedDataError) -> BinaryReader {
            let (size, overflows) = count.multipliedReportingOverflow(by: recordSize)
            guard !overflows else { throw file.malformed("\(count) \(name) are too many") }
            return try file.subreader(at: offset, count: size, section: name)
        }

        /// Reads the records.
        ///
        /// - Parameters:
        ///   - file: A reader for the whole file.
        ///   - read: Reads a record from a reader that holds nothing else.
        /// - Returns: The records in their order.
        /// - Throws: `MalformedDataError` if the part doesn't lie within the file, or the error of a record.
        func records<Record>(
            in file: BinaryReader, _ read: (inout BinaryReader) throws(MalformedDataError) -> Record
        ) throws(MalformedDataError) -> [Record] {
            let part = try reader(in: file)
            var records: [Record] = []
            records.reserveCapacity(count)
            for index in 0..<count {
                var record = try part.subreader(at: index * recordSize, count: recordSize, section: name)
                records.append(try read(&record))
            }
            return records
        }
    }

    /// The first four bytes of a model (`IDALIASHEADER`).
    static let magic = Array("IDP2".utf8)

    /// The version of every model of *Quake II* (`ALIAS_VERSION`).
    static let version: Int32 = 8

    /// The size of a skin's name in bytes (`MAX_SKINNAME`).
    static let skinNameSize = 64

    /// The size of a frame in front of its corners, in bytes.
    static let frameHeaderSize = 40

    /// The width of the skins in pixels.
    let skinWidth: Int

    /// The height of the skins in pixels.
    let skinHeight: Int

    /// The number of corners in a frame.
    let vertexCount: Int

    /// The names of the skins.
    let skins: Part

    /// The places in the skin.
    let textureCoordinates: Part

    /// The triangles.
    let triangles: Part

    /// The frames.
    let frames: Part

    /// The strips and fans, whose records are single numbers.
    let drawCommands: Part

    /// Reads the header and checks its numbers, but for the places of the parts.
    ///
    /// - Parameter file: A reader at the start of the file.
    /// - Throws: `MalformedDataError` if this isn't a model, or if it has too much or too little of something.
    init(_ file: BinaryReader) throws(MalformedDataError) {
        var reader = file
        guard try reader.readBytes(Self.magic.count).elementsEqual(Self.magic) else {
            throw file.malformed("it is not a model")
        }
        let version = try reader.readInteger(as: Int32.self)
        guard version == Self.version else {
            throw reader.malformed("the version is \(version) and should be \(Self.version)")
        }
        // The header is a plain list of integers.
        var numbers: [Int] = []
        for _ in 0..<15 { numbers.append(Int(try reader.readInteger(as: Int32.self))) }
        guard numbers.allSatisfy({ $0 >= 0 }) else { throw file.malformed("a number is negative") }
        (skinWidth, skinHeight, vertexCount) = (numbers[0], numbers[1], numbers[4])
        guard skinHeight <= PCXImage.maximumHeight else {
            throw file.malformed("a skin of \(skinHeight) rows is too tall")
        }
        guard (1...MD2Model.maximumVertexCount).contains(vertexCount) else {
            throw file.malformed("\(vertexCount) corners aren't between 1 and \(MD2Model.maximumVertexCount)")
        }
        guard numbers[3] <= MD2Model.maximumSkinCount else {
            throw file.malformed("\(numbers[3]) skins are too many")
        }
        guard numbers[5] > 0, numbers[6] > 0, numbers[8] > 0 else {
            throw file.malformed("it has no texture coordinates, no triangles or no frames")
        }
        guard numbers[2] >= Self.frameHeaderSize + vertexCount * 4 else {
            throw file.malformed("a frame of \(numbers[2]) bytes has no room for its corners")
        }
        skins = Part(name: "skins", offset: numbers[9], count: numbers[3], recordSize: Self.skinNameSize)
        textureCoordinates = Part(
            name: "texture coordinates", offset: numbers[10], count: numbers[5], recordSize: 4)
        triangles = Part(name: "triangles", offset: numbers[11], count: numbers[6], recordSize: 12)
        frames = Part(name: "frames", offset: numbers[12], count: numbers[8], recordSize: numbers[2])
        drawCommands = Part(name: "draw commands", offset: numbers[13], count: numbers[7], recordSize: 4)
    }
}
