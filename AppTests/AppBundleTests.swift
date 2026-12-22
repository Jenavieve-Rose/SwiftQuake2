// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Testing

/// Tests of the built app, which hosts them, so `Bundle.main` is the app's own bundle.
@Suite("App bundle")
struct AppBundleTests {
    @Test("The app names itself and needs macOS 27")
    func identity() {
        #expect(Bundle.main.bundleIdentifier == "org.swiftquake2.SwiftQuake2")
        #expect(Bundle.main.object(forInfoDictionaryKey: "LSMinimumSystemVersion") as? String == "27.0")
    }

    @Test("The app is built for Apple silicon only")
    func architecture() {
        let architectures = Bundle.main.executableArchitectures?.map(\.intValue)
        #expect(architectures == [NSBundleExecutableArchitectureARM64])
    }

    @Test("The licence and the notice are inside the app", arguments: ["COPYING", "NOTICE"])
    func licence(name: String) throws {
        let file = try #require(Bundle.main.url(forResource: name, withExtension: nil))
        #expect(try !Data(contentsOf: file).isEmpty)
    }

    @Test("No game data is inside the app")
    func noGameData() throws {
        let resources = try #require(Bundle.main.resourceURL)
        let files = try FileManager.default.subpathsOfDirectory(atPath: resources.path())
        let gameTypes = ["pak", "pkz", "bsp", "cin", "dm2", "md2", "pcx", "wal"]
        #expect(files.filter { gameTypes.contains(($0 as NSString).pathExtension.lowercased()) } == [])
    }
}
