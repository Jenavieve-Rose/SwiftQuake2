// SPDX-License-Identifier: GPL-2.0-or-later
// The headers of id's qcommon/qfiles.h, and the CMod_Load functions of qcommon/cmodel.c.
import Quake2Foundation

/// The header of a map: where each of its lumps is.
struct BSPLumpReader {
    /// A reader for each lump, in the order of ``BSPLump``.
    private let lumps: [BinaryReader]

    /// Reads the header and checks the place and the size of every lump.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a map of *Quake II*, a lump doesn't lie within the file or has an
    ///   uneven size, or there are too few or too many records in it.
    init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let file = BinaryReader(bytes, file: name, section: "header")
        var header = file
        guard try header.readBytes(BSPFile.magic.count).elementsEqual(BSPFile.magic) else {
            throw file.malformed("it is not a map")
        }
        let version = try header.readInteger(as: Int32.self)
        guard version == BSPFile.version else {
            throw header.malformed("the version is \(version) and should be \(BSPFile.version)")
        }
        var lumps: [BinaryReader] = []
        for lump in BSPLump.allCases {
            let offset = Int(try header.readInteger(as: Int32.self))
            let length = Int(try header.readInteger(as: Int32.self))
            let reader = try file.subreader(at: offset, count: length, section: "\(lump)")
            guard length % lump.recordSize == 0 else {
                throw reader.malformed("\(length) bytes aren't a multiple of \(lump.recordSize)")
            }
            let count = length / lump.recordSize
            guard lump.allowedCounts.contains(count) else {
                throw reader.malformed("there are \(count) of them, and \(lump.allowedCounts) are allowed")
            }
            lumps.append(reader)
        }
        self.lumps = lumps
    }

    /// Returns a reader at the start of a lump.
    ///
    /// - Parameter lump: The lump.
    /// - Returns: The reader.
    func reader(for lump: BSPLump) -> BinaryReader {
        lumps[lump.rawValue]
    }

    /// Returns a lump as it is in the file.
    ///
    /// - Parameter lump: The lump.
    /// - Returns: All of its bytes.
    /// - Throws: `MalformedDataError` if the file ends first.
    func bytes(of lump: BSPLump) throws(MalformedDataError) -> ArraySlice<UInt8> {
        var reader = lumps[lump.rawValue]
        return try reader.readBytes(reader.remainingCount)
    }

    /// Reads the records of a lump.
    ///
    /// - Parameters:
    ///   - lump: The lump.
    ///   - read: Reads one record and moves the reader past it.
    /// - Returns: The records in their order.
    /// - Throws: The error of the first record that has one.
    func records<Record>(
        of lump: BSPLump, _ read: (inout BinaryReader) throws(MalformedDataError) -> Record
    ) throws(MalformedDataError) -> [Record] {
        var reader = lumps[lump.rawValue]
        let count = reader.remainingCount / lump.recordSize
        var records: [Record] = []
        records.reserveCapacity(count)
        for _ in 0..<count { records.append(try read(&reader)) }
        return records
    }

    /// Reads a lump of plain integers.
    ///
    /// - Parameter lump: The lump.
    /// - Returns: The integers in their order.
    /// - Throws: `MalformedDataError` if the file ends first.
    func integers<Value: FixedWidthInteger>(of lump: BSPLump) throws(MalformedDataError) -> [Value] {
        try records(of: lump) { reader throws(MalformedDataError) in try reader.readInteger(as: Value.self) }
    }

    /// Returns the error for a record that points to something that isn't there.
    ///
    /// - Parameters:
    ///   - lump: The record's lump.
    ///   - index: The record's position in it.
    ///   - reason: What is wrong.
    /// - Returns: The error, with the place of the record in the file.
    func malformed(_ lump: BSPLump, _ index: Int, _ reason: String) -> MalformedDataError {
        var reader = lumps[lump.rawValue]
        // A record that was read lies within its lump, so this can't fail.
        try? reader.seek(to: index * lump.recordSize)
        return reader.malformed("number \(index): \(reason)")
    }
}
