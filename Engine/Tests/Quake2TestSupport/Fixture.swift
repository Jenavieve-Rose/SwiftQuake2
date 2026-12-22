// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

/// A capture from the reference build, kept in the test target's `Fixtures` folder.
///
/// `Scripts/parity.sh` writes these files by running id's own C, and fails if a new run differs from the file
/// in the repository. Swift tests compare the port with them, so they need neither the reference nor a C
/// compiler. A capture is text: comment lines that start with `#`, one line of column names, then one row for
/// each measurement, with tabs between the columns.
///
/// ```swift
/// let capture = try Fixture(named: "reference-server-base1.tsv")
/// #expect(capture.columns.first == "frame")
/// ```
public struct Fixture: Sendable, Hashable {
    /// The names of the columns, from left to right.
    public let columns: [String]

    /// The rows below the column names, each with as many values as there are columns.
    public let rows: [[String]]

    /// Reads a fixture from the folder beside the test file that asks for it.
    ///
    /// - Parameters:
    ///   - name: The file's name, with its extension.
    ///   - testFile: The path of the calling test file. Leave it out.
    /// - Throws: A Foundation error if the file can't be read, or ``FixtureError`` if it isn't a table.
    public init(named name: String, testFile: String = #filePath) throws {
        let folder = URL(filePath: testFile).deletingLastPathComponent().appending(path: "Fixtures")
        try self.init(text: String(contentsOf: folder.appending(path: name), encoding: .utf8))
    }

    /// Creates a fixture from the text of a capture.
    ///
    /// - Parameter text: The whole file.
    /// - Throws: ``FixtureError`` if there are no column names or a row has another number of values.
    public init(text: String) throws(FixtureError) {
        let lines = text.split(separator: "\n").filter { !$0.hasPrefix("#") }
        let table = lines.map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        guard let header = table.first else { throw .noColumns }
        for (index, row) in table.enumerated() where row.count != header.count {
            throw .unevenRow(index)
        }
        columns = header
        rows = Array(table.dropFirst())
    }

    /// Returns every value in a column, from the first row to the last.
    ///
    /// - Parameter name: The column's name.
    /// - Returns: The values, or `nil` if no column has that name.
    public func values(in name: String) -> [String]? {
        guard let index = columns.firstIndex(of: name) else { return nil }
        return rows.map { $0[index] }
    }
}

/// A reason why a file isn't a capture that ``Fixture`` can read.
public enum FixtureError: Error, Hashable {
    /// The file has no line of column names.
    case noColumns

    /// The row at the given position, counting the column names as row 0, has too few or too many values.
    case unevenRow(Int)
}
