// SPDX-License-Identifier: GPL-2.0-or-later

/// What happened while the port ran a ``TraceScript``, in the form in which the reference records it.
///
/// Each row has a step's line number, a kind and a text. As in the reference, what is printed during a step is
/// gathered into one row, which comes before the next row of another kind.
///
/// ```swift
/// var trace = Trace()
/// trace.begin(step)
/// trace.add("token", "worldspawn")
/// #expect(trace.difference(from: capture) == nil)
/// ```
public struct Trace: Sendable {
    /// The rows so far, each with the three columns of the capture.
    private var rows: [[String]] = []

    /// The line number of the current step.
    private var line = 0

    /// The text printed since the last row.
    private var printed = ""

    /// Creates an empty trace.
    public init() {}

    /// Ends the step before and starts another.
    ///
    /// - Parameter step: The step whose rows follow.
    public mutating func begin(_ step: TraceScript.Step) {
        flush()
        line = step.line
    }

    /// Adds to the text that the current step printed.
    ///
    /// - Parameter text: The text, with its line ends.
    public mutating func print(_ text: String) {
        printed += text
    }

    /// Adds a row for the current step.
    ///
    /// - Parameters:
    ///   - kind: What the row is about, in the reference's words.
    ///   - text: The text or number.
    public mutating func add(_ kind: String, _ text: String) {
        flush()
        rows.append([String(line), kind, Self.escape(text)])
    }

    /// Describes the first row that isn't as in the reference's capture.
    ///
    /// - Parameter capture: The reference's trace of the same script.
    /// - Returns: Both rows, or `nil` if the traces are the same.
    public func difference(from capture: Fixture) -> String? {
        var complete = self
        complete.flush()
        for index in 0..<max(complete.rows.count, capture.rows.count) {
            let port = index < complete.rows.count ? complete.rows[index] : []
            let reference = index < capture.rows.count ? capture.rows[index] : []
            if port != reference {
                return "row \(index): the port gives \(port), the reference \(reference)"
            }
        }
        return nil
    }

    /// Turns the text printed since the last row into a row of its own.
    private mutating func flush() {
        guard !printed.isEmpty else { return }
        rows.append([String(line), "print", Self.escape(printed)])
        printed = ""
    }

    /// Returns a text with the escapes that `script.c` writes.
    ///
    /// - Parameter text: Any text whose scalars are all below 256.
    /// - Returns: The text in printable ASCII.
    private static func escape(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\n": result += "\\n"
            case "\t": result += "\\t"
            case "\\": result += "\\\\"
            case " "..."~": result.unicodeScalars.append(scalar)
            default:
                let digits = String(scalar.value, radix: 16)
                result += "\\x" + (digits.count < 2 ? "0" + digits : digits)
            }
        }
        return result
    }
}
