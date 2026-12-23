// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

/// How a stage of the engine that has many independent parts runs them (design doc, section 6.1).
///
/// The console variable `com_parallel` decides. Both ways give the same results in the same order, and the same
/// error if there is one, so a player sees no difference but the time it takes.
///
/// ```swift
/// let maps = try await execution.map(names) { name throws(EngineError) in try load(name) }
/// ```
public enum StageExecution: Hashable, Sendable {
    /// One part after the other.
    case serial

    /// As many parts at once as the Mac has cores.
    case parallel

    /// The name of the console variable that decides.
    public static let variableName = "com_parallel"

    /// Creates the way that the console variable asks for.
    ///
    /// - Parameter variableValue: The value of `com_parallel`: 0 for serial, anything else for parallel.
    public init(variableValue: Float) {
        self = variableValue == 0 ? .serial : .parallel
    }

    /// Returns the results of a function for each of some inputs.
    ///
    /// The number of parts that run at once is limited, so any number of inputs is allowed.
    ///
    /// - Parameters:
    ///   - inputs: The inputs.
    ///   - transform: The function. It must depend on nothing but its input, which is its argument.
    /// - Returns: The results in the order of the inputs.
    /// - Throws: The error of the first input that has one, whichever part failed first.
    public func map<Input: Sendable, Output: Sendable, Failure: Error>(
        _ inputs: [Input], _ transform: @escaping @Sendable (Input) throws(Failure) -> Output
    ) async throws(Failure) -> [Output] {
        guard self == .parallel else {
            var outputs: [Output] = []
            outputs.reserveCapacity(inputs.count)
            for input in inputs { outputs.append(try transform(input)) }
            return outputs
        }
        let results = await Self.results(of: inputs, transform)
        var outputs: [Output] = []
        outputs.reserveCapacity(inputs.count)
        for index in inputs.indices {
            guard let result = results[index] else { continue }
            outputs.append(try result.get())
        }
        return outputs
    }

    /// Returns what a function gives for each of some inputs, worked out side by side.
    ///
    /// - Parameters:
    ///   - inputs: The inputs.
    ///   - transform: The function, whose argument is the input.
    /// - Returns: A result or an error for each input's position.
    private static func results<Input: Sendable, Output: Sendable, Failure: Error>(
        of inputs: [Input], _ transform: @escaping @Sendable (Input) throws(Failure) -> Output
    ) async -> [Int: Result<Output, Failure>] {
        await withTaskGroup(of: (Int, Result<Output, Failure>).self) { group in
            var results: [Int: Result<Output, Failure>] = [:]
            results.reserveCapacity(inputs.count)
            var waiting = Array(inputs.enumerated()).makeIterator()
            for _ in 0..<ProcessInfo.processInfo.activeProcessorCount {
                guard let (index, input) = waiting.next() else { break }
                group.addTask { (index, Result { () throws(Failure) in try transform(input) }) }
            }
            while let (index, result) = await group.next() {
                results[index] = result
                guard let (next, input) = waiting.next() else { continue }
                group.addTask { (next, Result { () throws(Failure) in try transform(input) }) }
            }
            return results
        }
    }
}
