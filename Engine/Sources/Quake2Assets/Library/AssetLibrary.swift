// SPDX-License-Identifier: GPL-2.0-or-later
public import Quake2FileSystem
public import Quake2Foundation

/// What became of an asset that was asked for.
///
/// ```swift
/// if case .refused(let message) = library.load(PCXImage.self, named: name) { console.print(message) }
/// ```
public enum LoadedAsset<Asset: Sendable>: Sendable {
    /// The asset.
    case loaded(Asset)

    /// There is no such file.
    case missing

    /// The file is damaged or can't be read, for the reason given. The game goes on as if there were none.
    case refused(String)

    /// The asset, or `nil` if there is none to use.
    public var asset: Asset? {
        if case .loaded(let asset) = self { asset } else { nil }
    }
}

extension LoadedAsset: Equatable where Asset: Equatable {}

/// Finds and decodes assets.
///
/// A damaged file never ends the game (bugs B-3.1 to B-3.8): its error is an answer like any other.
///
/// ```swift
/// let library = AssetLibrary(files: files)
/// let pictures = await library.load(PCXImage.self, named: names, execution: .parallel)
/// ```
public struct AssetLibrary: Sendable {
    /// The files of the game.
    public let files: GameFileSystem

    /// Creates a library.
    ///
    /// - Parameter files: The files of the game.
    public init(files: GameFileSystem) {
        self.files = files
    }

    /// Finds and decodes an asset.
    ///
    /// - Parameters:
    ///   - type: The kind of asset.
    ///   - name: The file's name.
    /// - Returns: The asset, or why there is none.
    public func load<Asset: GameAsset>(_ type: Asset.Type, named name: String) -> LoadedAsset<Asset> {
        load(name) { bytes throws(MalformedDataError) in try Asset(bytes, name: name) }
    }

    /// Finds a file and decodes it in some way.
    ///
    /// - Parameters:
    ///   - name: The file's name.
    ///   - decode: Decodes the file's contents.
    /// - Returns: The result, or why there is none.
    func load<Asset: Sendable>(
        _ name: String, _ decode: ([UInt8]) throws(MalformedDataError) -> Asset
    ) -> LoadedAsset<Asset> {
        guard let file = files.file(named: name) else { return .missing }
        let bytes: [UInt8]
        do { bytes = try file.contents() } catch { return .refused("\(name): \(error)") }
        do { return .loaded(try decode(bytes)) } catch { return .refused(error.description) }
    }

    /// Finds and decodes many assets of one kind, side by side if that is asked for.
    ///
    /// - Parameters:
    ///   - type: The kind of asset.
    ///   - names: The files' names.
    ///   - execution: Whether to work side by side, which gives the same result.
    /// - Returns: The assets in the order of the names.
    public func load<Asset: GameAsset>(
        _ type: Asset.Type, named names: [String], execution: StageExecution
    ) async -> [LoadedAsset<Asset>] {
        await execution.map(names) { name in load(type, named: name) }
    }
}
