// swift-tools-version: 6.4
// SPDX-License-Identifier: GPL-2.0-or-later
import PackageDescription

/// The compiler settings shared by every target in the package.
///
/// They enable the upcoming language features the project relies on, turn on strict memory safety and make
/// each warning an error. No target opts out (design doc, section 5.1).
let strictSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .strictMemorySafety(),
    .treatAllWarnings(as: .error),
]

/// One layer of the engine: modules that may import the layers below, but not each other unless they say so.
///
/// ``layers`` lists them from the bottom up. A module's imports are every module of the layers below it, so
/// the table can't describe a dependency that points upward.
///
/// ```swift
/// Layer(name: "Play", modules: ["Quake2Client", "Quake2Server"])
/// ```
struct Layer {
    /// The layer's name in section 6 of the design doc.
    let name: String

    /// The names of the modules in the layer, each a target, a library product and a folder in `Sources`.
    let modules: [String]
}

/// The engine's layers, from the lowest to the highest (design doc, section 6).
///
/// The two Core, Data and Runtime modules depend on each other in one direction, so each has a layer of its own
/// here: messages carry a player's movement and commands, which are declared beside the code that runs them.
let layers = [
    Layer(name: "Core: foundation", modules: ["Quake2Foundation"]),
    Layer(name: "Core: commands", modules: ["Quake2Commands"]),
    Layer(name: "Data: files", modules: ["Quake2FileSystem"]),
    Layer(name: "Data: assets", modules: ["Quake2Assets"]),
    Layer(name: "Runtime: movement", modules: ["Quake2Collision"]),
    Layer(name: "Runtime: messages", modules: ["Quake2Networking"]),
    Layer(name: "Game", modules: ["Quake2Game"]),
    Layer(name: "Game modules", modules: ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF"]),
    Layer(name: "Play", modules: ["Quake2Client", "Quake2Server"]),
    Layer(name: "Host", modules: ["Quake2Host"]),
    Layer(name: "Backends", modules: ["Quake2MetalRenderer", "Quake2SoftwareRenderer", "Quake2Audio"]),
]

/// The modules that a layer's position would allow but the design forbids, by importing module.
///
/// The server never names a game's own types and the client never reaches a game module: both see only the
/// protocols in `Quake2Game`. The host chooses the game module, and the backends conform to protocols that
/// the client declares.
let forbiddenImports: [String: Set<String>] = [
    "Quake2Client": ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF"],
    "Quake2Server": ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF"],
    "Quake2MetalRenderer": ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF", "Quake2Server", "Quake2Host"],
    "Quake2SoftwareRenderer": ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF", "Quake2Server", "Quake2Host"],
    "Quake2Audio": ["Quake2Reckoning", "Quake2GroundZero", "Quake2CTF", "Quake2Server", "Quake2Host"],
]

/// The names of every engine module, from the lowest layer to the highest.
let engineModules = layers.flatMap(\.modules)

/// The engine modules that have a test target, `Tests/<Module>Tests`.
///
/// A module joins the list with its first code; `Scripts/check-test-targets.sh` fails until it does.
let testedModules = [
    "Quake2Foundation", "Quake2Commands", "Quake2FileSystem", "Quake2Assets", "Quake2Collision", "Quake2Networking",
    "Quake2Game", "Quake2Server",
]

/// Returns the modules that a module may import: all of the layers below it, less the forbidden ones.
///
/// - Parameter module: The name of an engine module in ``layers``.
/// - Returns: The names of the modules it may import, from the lowest layer up.
func dependencies(of module: String) -> [Target.Dependency] {
    let lowerLayers = layers.prefix { !$0.modules.contains(module) }
    let forbidden = forbiddenImports[module] ?? []
    return lowerLayers.flatMap(\.modules).filter { !forbidden.contains($0) }.map { .byName(name: $0) }
}

/// The library targets, one for each engine module.
let engineTargets: [Target] = engineModules.map { module in
    .target(name: module, dependencies: dependencies(of: module), swiftSettings: strictSettings)
}

/// The command-line tool, and the support library that the test targets share.
let toolTargets: [Target] = [
    .executableTarget(
        name: "q2tool", dependencies: engineModules.map { .byName(name: $0) }, swiftSettings: strictSettings),
    .target(name: "Quake2TestSupport", path: "Tests/Quake2TestSupport", swiftSettings: strictSettings),
]

/// The test targets: one for each tested module, and one for the test support itself.
///
/// Tests read their fixtures from the source tree, so a `Fixtures` folder is excluded instead of copied.
let testTargets: [Target] =
    testedModules.map { module in
        .testTarget(
            name: "\(module)Tests", dependencies: [.byName(name: module), "Quake2TestSupport"],
            exclude: ["Fixtures"], swiftSettings: strictSettings)
    } + [
        .testTarget(
            name: "Quake2TestSupportTests", dependencies: ["Quake2TestSupport"], exclude: ["Fixtures"],
            swiftSettings: strictSettings)
    ]

/// The engine package: a library for each module, `q2tool`, and the test support that the app's tests share.
let package = Package(
    name: "SwiftQuake2Engine",
    platforms: [.macOS(.v27)],
    products: (engineModules + ["Quake2TestSupport"]).map { .library(name: $0, targets: [$0]) }
        + [.executable(name: "q2tool", targets: ["q2tool"])],
    targets: engineTargets + toolTargets + testTargets,
    swiftLanguageModes: [.v6]
)
