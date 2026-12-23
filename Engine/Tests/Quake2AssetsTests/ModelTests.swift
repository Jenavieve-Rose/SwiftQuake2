// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Models and sprites")
struct ModelTests {
    @Test("3.5: a model's skins, places, triangles, frames and fans")
    func model() throws {
        let model = try MD2Model(MD2Builder().bytes, name: "test.md2")
        #expect(model.skins == ["models/test/skin.pcx"] && [model.skinWidth, model.skinHeight] == [32, 16])
        #expect(model.textureCoordinates == [[0, 0], [32, 0], [0, 16]])
        #expect(model.triangles.map(\.vertices) == [[0, 1, 2]])
        #expect(model.triangles.map(\.textureCoordinates) == [[2, 1, 0]])
        #expect(model.frames.map(\.name) == ["stand0", "stand1"])
        #expect(model.frames[1].vertices.map(\.normal) == [5, 161, 0])
        #expect(model.frames[1].position(of: 1) == [117.5, 0, 1])
        #expect(model.frames[1].position(of: 2) == [-10, 128, 3])
        #expect(model.drawCommands.map(\.isFan) == [true])
        #expect(model.drawCommands[0].vertices.map(\.vertex) == [0, 1, 2])
        #expect(model.drawCommands[0].vertices[1].textureCoordinates == [1, 0])
    }

    @Test(
        "B-3.3: every number of the header that is negative, too large or points nowhere",
        arguments: MD2Builder.Field.allCases)
    func damagedHeader(field: MD2Builder.Field) {
        // Neither id's renderers nor the port use the skins' size to find anything, nor the end of the file here.
        let harmless: Set<MD2Builder.Field> = [.skinWidth, .endOffset]
        for value in [-1, Int32.min, .max] where !(harmless.contains(field) && value > 0) {
            var builder = MD2Builder()
            builder.header[field] = value
            #expect(throws: MalformedDataError.self, "\(value)") { try MD2Model(builder.bytes, name: "") }
        }
    }

    @Test(
        "B-3.3: the limits of id's code, and a model without anything to draw",
        arguments: [
            (MD2Builder.Field.version, 7), (.skinHeight, 481), (.skinCount, 33), (.vertexCount, 0),
            (.vertexCount, 2049), (.coordinateCount, 0), (.triangleCount, 0), (.frameCount, 0), (.frameCount, 3),
            (.frameSize, 51),
        ] as [(MD2Builder.Field, Int32)])
    func limits(field: MD2Builder.Field, value: Int32) {
        var builder = MD2Builder()
        builder.header[field] = value
        #expect(throws: MalformedDataError.self) { try MD2Model(builder.bytes, name: "") }
    }

    @Test("B-3.3: 32 skins are the most, however long the file is")
    func skinLimit() throws {
        for count in [32, 33] {
            var builder = MD2Builder()
            builder.parts[0] = Array(repeatElement(builder.parts[0], count: count).joined())
            builder.header[.skinCount] = Int32(count)
            let model = try? MD2Model(builder.bytes, name: "")
            #expect(model?.skins.count == (count == 32 ? 32 : nil))
        }
    }

    @Test("B-3.3: a corner, a normal or a strip that isn't there")
    func damagedParts() throws {
        // The part, the byte in it, and its new value.
        for damage in [(2, 0, 3), (2, 5, 1), (2, 10, 3), (3, 43, 162), (4, 0, 0xFC), (4, 12, 3), (4, 15, 0x80)] {
            var builder = MD2Builder()
            builder.parts[damage.0][damage.1] = UInt8(damage.2)
            #expect(throws: MalformedDataError.self, "\(damage)") { try MD2Model(builder.bytes, name: "") }
        }
        var builder = MD2Builder()
        builder.header[.commandCount] = 10
        #expect(throws: MalformedDataError.self) { try MD2Model(builder.bytes, name: "") }
        builder.header[.commandCount] = 0
        #expect(try MD2Model(builder.bytes, name: "").drawCommands.isEmpty)
        builder.magic = "IDP3"
        #expect(throws: MalformedDataError.self) { try MD2Model(builder.bytes, name: "") }
    }

    /// Returns a sprite.
    ///
    /// - Parameters:
    ///   - frameCount: The number of frames that the header gives.
    ///   - version: The version.
    /// - Returns: The file, which has two frames.
    static func sprite(frameCount: Int32 = 2, version: Int32 = 2) -> [UInt8] {
        var file = ByteBuilder()
        file.append(text: "IDS2")
        file.append(integers: [version, frameCount])
        for index in 0..<2 {
            file.append(integers: [32, 16, -4, Int32(index)])
            file.append(text: "sprites/test_\(index).pcx", paddedTo: 64)
        }
        return file.bytes
    }

    @Test("3.5: a sprite's pictures, and one with a wrong number of them (B-3.3)")
    func sprite() throws {
        let frames = try SP2Sprite(Self.sprite(), name: "test.sp2").frames
        #expect(frames.map(\.picture) == ["sprites/test_0.pcx", "sprites/test_1.pcx"])
        #expect([frames[1].width, frames[1].height] == [32, 16] && frames[1].origin == [-4, 1])
        for count in [0, -1, 3, 33, Int32.max] {
            #expect(throws: MalformedDataError.self) { try SP2Sprite(Self.sprite(frameCount: count), name: "") }
        }
        #expect(throws: MalformedDataError.self) { try SP2Sprite(Self.sprite(version: 1), name: "") }
        #expect(throws: MalformedDataError.self) { try SP2Sprite(MD2Builder().bytes, name: "") }
    }
}
