// SPDX-License-Identifier: GPL-2.0-or-later
// portalopen, FloodAreaConnections and the functions around them, of id's qcommon/cmodel.c.
public import Quake2Assets
public import Quake2Foundation

/// Which of a map's areas are connected by open doors.
///
/// What lies behind a closed door is neither sent to a player nor heard. The server keeps one of these for its map
/// and changes it when the game opens a door.
///
/// ```swift
/// var areas = AreaConnections(map)
/// areas.setPortal(3, isOpen: true)
/// if areas.areConnected(player.area, monster.area) { send(monster) }
/// ```
public struct AreaConnections: Sendable, Hashable {
    /// The number of doors in a saved game (`MAX_MAP_AREAPORTALS`).
    private static let savedPortalCount = 1024

    /// The positions of each area's doors in ``portals``.
    private let areas: [Range<Int>]

    /// The doors, each with the area behind it.
    private let portals: [BSPAreaPortal]

    /// Whether each door is open, by its number (`portalopen`).
    private var isOpen = Array(repeating: false, count: savedPortalCount)

    /// The group of connected areas that each area belongs to (`floodnum`).
    private var groups: [Int] = []

    /// Whether everything counts as connected, for looking for faults (`map_noareas`).
    public var showsEverything = false

    /// Creates the connections of a map whose doors are all closed.
    ///
    /// - Parameter map: The map.
    public init(_ map: CollisionMap) {
        areas = map.areas
        portals = map.areaPortals
        connect()
    }

    /// The number of areas.
    ///
    /// Area 0 is what lies outside of all others.
    public var areaCount: Int {
        areas.count
    }

    /// Opens or closes a door (`CM_SetAreaPortalState`).
    ///
    /// - Parameters:
    ///   - number: The door's number, which the map gives it.
    ///   - isOpen: Whether it is to be open.
    /// - Returns: `false` if there can be no such door, and nothing was changed (bug B-4.1).
    public mutating func setPortal(_ number: Int, isOpen: Bool) -> Bool {
        guard number >= 0, number <= portals.count, number < Self.savedPortalCount else { return false }
        self.isOpen[number] = isOpen
        connect()
        return true
    }

    /// Returns whether open doors lead from one area to another (`CM_AreasConnected`).
    ///
    /// - Parameters:
    ///   - first: An area.
    ///   - second: Another area.
    /// - Returns: `true` if they do. An area that doesn't exist is connected to none.
    public func areConnected(_ first: Int, _ second: Int) -> Bool {
        if showsEverything { return true }
        guard groups.indices.contains(first), groups.indices.contains(second) else { return false }
        return groups[first] == groups[second]
    }

    /// Returns the areas that are connected with an area, as a player's view gets them (`CM_WriteAreaBits`).
    ///
    /// - Parameter area: The area. From area 0 all others can be seen.
    /// - Returns: One bit for each area, the lowest bit of the first byte for area 0.
    public func bits(from area: Int) -> [UInt8] {
        let size = (areas.count + 7) / 8
        if showsEverything { return Array(repeating: 255, count: size) }
        var bits = Array(repeating: UInt8(0), count: size)
        for other in areas.indices where area == 0 || areConnected(area, other) { bits[other / 8] |= 1 << (other % 8) }
        return bits
    }

    /// The doors as a saved game has them: an integer of 32 bits for each, 1 for open (`CM_WritePortalState`).
    public var savedState: [UInt8] {
        isOpen.flatMap { [$0 ? 1 : 0, 0, 0, 0] }
    }

    /// Opens and closes all doors as in a saved game (`CM_ReadPortalState`).
    ///
    /// - Parameters:
    ///   - state: What ``savedState`` gave.
    ///   - name: The name of the saved game, for errors.
    /// - Throws: `MalformedDataError` if the state has another size. Nothing is changed then.
    public mutating func restore(from state: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(state, file: name)
        var restored: [Bool] = []
        for _ in 0..<Self.savedPortalCount { restored.append(try reader.readInteger(as: Int32.self) != 0) }
        guard reader.remainingCount == 0 else { throw reader.malformed("there is more than the doors") }
        isOpen = restored
        connect()
    }

    /// Finds the groups of connected areas (`FloodAreaConnections`, `FloodArea_r`).
    ///
    /// An area that has a group keeps it. id's code ended the game with an error if a door led from a later group
    /// into it, which only happens in a map where one side of the door is missing (bug B-4.3).
    ///
    /// Such a door can lead into area 0, which has no group of its own. It then keeps the last one it was given, even
    /// when the door is closed again, and that goes to the players as one bit, so it is kept here too.
    private mutating func connect() {
        let lastOutside = groups.first ?? 0
        groups = Array(repeating: 0, count: areas.count)
        var group = 0
        for start in areas.indices.dropFirst() where groups[start] == 0 {
            group += 1
            groups[start] = group
            var waiting = [start]
            while let area = waiting.popLast() {
                for portal in portals[areas[area]] where isOpen[portal.number] && groups[portal.otherArea] == 0 {
                    groups[portal.otherArea] = group
                    waiting.append(portal.otherArea)
                }
            }
        }
        if groups.first == 0 { groups[0] = lastOutside }
    }
}
