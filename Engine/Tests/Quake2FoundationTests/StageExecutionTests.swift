// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Parallel stages")
struct StageExecutionTests {
    @Test("Both ways give the results in the order of the inputs", arguments: [StageExecution.serial, .parallel])
    func order(execution: StageExecution) async throws {
        let results = try await execution.map(Array(0..<1000)) { index throws(EngineError) in index * 2 }
        #expect(results == (0..<1000).map { $0 * 2 })
        #expect(try await execution.map([Int]()) { index throws(EngineError) in index }.isEmpty)
    }

    @Test("Of several errors, both ways throw the first", arguments: [StageExecution.serial, .parallel])
    func firstError(execution: StageExecution) async {
        await #expect(throws: EngineError.drop("30")) {
            _ = try await execution.map(Array(0..<100)) { index throws(EngineError) in
                if index >= 30 { throw .drop("\(index)") }
                return index
            }
        }
    }

    @Test(
        "The console variable decides",
        arguments: [(0, StageExecution.serial), (1, .parallel)] as [(Float, StageExecution)])
    func variable(value: Float, execution: StageExecution) {
        #expect(StageExecution(variableValue: value) == execution)
    }
}
