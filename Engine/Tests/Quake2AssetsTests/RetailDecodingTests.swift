// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite(
    "The retail pictures, models and sounds", .tags(.retailData, .parity, .long), .enabled(if: RetailData.isAvailable))
struct RetailDecodingTests {
    /// Compares the digest of all files of one kind in every archive with the reference's.
    ///
    /// The files are decoded with `com_parallel` 0 and 1, which must give the same (audit A3.3).
    ///
    /// - Parameters:
    ///   - type: The kind of asset.
    ///   - fileExtension: The extension of its files.
    ///   - capture: The name of the reference's capture.
    ///   - add: Adds an asset to a digest in the way of the reference's program.
    /// - Throws: An error if a file can't be read or decoded.
    private func compare<Asset: GameAsset>(
        _ type: Asset.Type, extension fileExtension: String, with capture: String,
        _ add: @Sendable (Asset, inout AssetDigest) -> Void
    ) async throws {
        let rows = try Fixture(named: capture).rows.filter { $0[1] == fileExtension }
        #expect(rows.map { $0[0] } == RetailAssets.archives)
        for row in rows {
            let files = try await RetailAssets().files(in: row[0], extension: fileExtension)
            #expect(files.count == Int(row[2]))
            let decode: @Sendable (RetailAssets.File) throws(MalformedDataError) -> Asset = {
                file throws(MalformedDataError) in try Asset(file.bytes, name: file.name)
            }
            let assets = try await StageExecution.parallel.map(files, decode)
            let isSame = try await StageExecution.serial.map(files, decode) == assets
            #expect(isSame)
            var digest = AssetDigest()
            for (file, asset) in zip(files, assets) {
                digest.add(file.name)
                add(asset, &digest)
            }
            #expect(digest.text == row[3], "\(row[0]), \(fileExtension)")
        }
    }

    @Test("T3.3: every PCX picture")
    func pictures() async throws {
        try await compare(PCXImage.self, extension: "pcx", with: "reference-images.tsv") { picture, digest in
            digest.add(picture.width, picture.height)
            digest.add(picture.pixels)
            digest.add(picture.palette.colors.flatMap { [$0.x, $0.y, $0.z] })
        }
    }

    @Test("T3.3: every WAL texture, in its four sizes")
    func textures() async throws {
        try await compare(WALTexture.self, extension: "wal", with: "reference-images.tsv") { texture, digest in
            digest.add(texture.width, texture.height)
            for level in texture.levels { digest.add(level) }
        }
    }

    @Test("T3.3: every TGA picture")
    func skies() async throws {
        try await compare(TGAImage.self, extension: "tga", with: "reference-images.tsv") { picture, digest in
            digest.add(picture.width, picture.height)
            digest.add(picture.pixels.flatMap { [$0.x, $0.y, $0.z, $0.w] })
        }
    }

    @Test("T3.3: the colour tables, whose mixes are two thirds of the first colour")
    func colorTables() throws {
        let files = try RetailAssets().fileSystem(for: "baseq2")
        let map = try ColorMap(
            #require(files.file(named: ColorMap.fileName)).contents(), name: ColorMap.fileName)
        let table = try InverseColorTable(
            #require(files.file(named: InverseColorTable.fileName)).contents(), name: InverseColorTable.fileName)
        // The first row is the brightest and the last is almost black.
        #expect(map.palette[Int(map.shade(8, row: 0))].x > map.palette[Int(map.shade(8, row: 32))].x)
        #expect(map.palette[Int(map.shade(15, row: 63))].x < 16)
        #expect(map.palette[Int(table.index(red: 31, green: 63, blue: 31))].x > 240)
        #expect(map.palette[Int(table.index(red: 31, green: 0, blue: 0))].z < 40)
        var distances = [0, 0]
        for first in 0..<255 {
            for second in 0..<255 {
                let mix = SIMD3<Int>(truncatingIfNeeded: map.palette[Int(map.blend(UInt8(first), UInt8(second)))].rgb)
                let colors = [first, second].map { SIMD3<Int>(truncatingIfNeeded: map.palette[$0].rgb) }
                for (index, weights) in [(2, 1), (1, 2)].enumerated() {
                    let difference = mix &* 3 &- colors[0] &* weights.0 &- colors[1] &* weights.1
                    distances[index] += (difference &* difference).wrappedSum()
                }
            }
        }
        #expect(distances[0] < distances[1])
    }

    @Test("T3.4: every MD2 model's frames, normals, triangles, strips and fans")
    func models() async throws {
        try await compare(MD2Model.self, extension: "md2", with: "reference-models.tsv") { model, digest in
            var bytes = ByteBuilder()
            let commandCount = model.drawCommands.reduce(1) { $0 + 1 + $1.vertices.count * 3 }
            bytes.append(integers: [model.skinWidth, model.skinHeight].map { Int32($0) })
            bytes.append(integers: [model.skins.count, model.frames[0].vertices.count].map { Int32($0) })
            bytes.append(integers: [model.textureCoordinates.count, model.triangles.count].map { Int32($0) })
            bytes.append(integers: [commandCount, model.frames.count].map { Int32($0) })
            for skin in model.skins { bytes.append(text: skin, paddedTo: 64) }
            for place in model.textureCoordinates { bytes.append(shorts: [place.x, place.y]) }
            for triangle in model.triangles {
                for corners in [triangle.vertices, triangle.textureCoordinates] {
                    for index in corners.indices { bytes.append(corners[index]) }
                }
            }
            for frame in model.frames {
                bytes.append(floats: [frame.scale.x, frame.scale.y, frame.scale.z])
                bytes.append(floats: [frame.translation.x, frame.translation.y, frame.translation.z])
                bytes.append(text: frame.name, paddedTo: 16)
                for vertex in frame.vertices {
                    bytes.append(bytes: [vertex.position.x, vertex.position.y, vertex.position.z, vertex.normal])
                }
            }
            for command in model.drawCommands {
                bytes.append(Int32(command.isFan ? -command.vertices.count : command.vertices.count))
                for vertex in command.vertices {
                    bytes.append(floats: [vertex.textureCoordinates.x, vertex.textureCoordinates.y])
                    bytes.append(Int32(vertex.vertex))
                }
            }
            bytes.append(Int32(0))
            digest.add(bytes.bytes)
        }
    }

    @Test("T3.4: every SP2 sprite")
    func sprites() async throws {
        try await compare(SP2Sprite.self, extension: "sp2", with: "reference-models.tsv") { sprite, digest in
            digest.add(sprite.frames.count)
            for frame in sprite.frames {
                digest.add(frame.width, frame.height, Int(frame.origin.x), Int(frame.origin.y))
                var name = ByteBuilder()
                name.append(text: frame.picture, paddedTo: 64)
                digest.add(name.bytes)
            }
        }
    }

    @Test("3.5: the soldier has what the design document counts")
    func soldier() throws {
        let name = "models/monsters/soldier/tris.md2"
        let file = try #require(try RetailAssets().fileSystem(for: "baseq2").file(named: name))
        let model = try MD2Model(file.contents(), name: name)
        let counts = [model.frames.count, model.frames[0].vertices.count, model.triangles.count, model.skins.count]
        #expect(counts == [475, 227, 434, 6])
    }

    @Test("T3.5: every WAV sound's samples and loop")
    func sounds() async throws {
        try await compare(WAVSound.self, extension: "wav", with: "reference-sounds.tsv") { sound, digest in
            let sampleSize = if case .eightBit = sound.samples { 1 } else { 2 }
            digest.add(sound.rate, sampleSize, sound.samples.count, sound.loopStart ?? -1)
            switch sound.samples {
            case .eightBit(let samples): digest.add(samples.map { UInt8(bitPattern: $0) })
            case .sixteenBit(let samples):
                var bytes = ByteBuilder()
                bytes.append(shorts: samples)
                digest.add(bytes.bytes)
            }
        }
    }
}

extension SIMD4<UInt8> {
    /// The colour without its opacity.
    fileprivate var rgb: SIMD3<UInt8> {
        SIMD3(x, y, z)
    }
}
