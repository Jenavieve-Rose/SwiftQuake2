// SPDX-License-Identifier: GPL-2.0-or-later
// ipfilter_t, StringToFilter and SV_FilterPacket of id's game/g_svcmds.c.

/// Network addresses that the operator of a server keeps out, or lets in.
///
/// ```swift
/// let filter = AddressFilter("192.246.40")  // all addresses that begin so
/// ```
struct AddressFilter: Sendable, Hashable {
    /// The four numbers of the address, where 0 stands for any (`compare`).
    var numbers: SIMD4<UInt8>

    /// Creates a filter from what the operator typed.
    ///
    /// Only the numbers that aren't 0 must match.
    ///
    /// - Parameter text: One to four numbers up to 255, with any character between them. Otherwise the result is `nil`.
    init?(_ text: String) {
        numbers = .zero
        var rest = Substring(text)
        for index in 0..<4 {
            let digits = rest.prefix { ("0"..."9").contains($0) }
            guard !digits.isEmpty, digits.count <= 3, let number = UInt8(digits) else { return nil }
            numbers[index] = number
            rest = rest.dropFirst(digits.count)
            if rest.isEmpty { return }
            rest = rest.dropFirst()
        }
    }

    /// Returns whether an address is one of these.
    ///
    /// - Parameter address: The address.
    /// - Returns: `true` if all numbers of the filter that aren't 0 are the same.
    func matches(_ address: SIMD4<UInt8>) -> Bool {
        (0..<4).allSatisfy { numbers[$0] == 0 || numbers[$0] == address[$0] }
    }

    /// The four numbers with full stops between them.
    var text: String { (0..<4).map { String(numbers[$0]) }.joined(separator: ".") }
}

/// All addresses that the operator of a server has listed (`ipfilters`).
///
/// The commands `sv addip` and `sv removeip` change it. It is kept until the server ends.
///
/// ```swift
/// if addressFilters.isRefused("10.0.0.7:27901", bansListed: true) { return "Banned." }
/// ```
struct AddressFilterList: Sendable, Hashable {
    /// How many there can be (`MAX_IPFILTERS`).
    static let limit = 1024

    /// The filters, in the order in which they came.
    private(set) var filters: [AddressFilter] = []

    /// Adds a filter.
    ///
    /// - Parameter filter: The filter.
    /// - Returns: `false` if the list is full.
    mutating func add(_ filter: AddressFilter) -> Bool {
        guard filters.count < Self.limit else { return false }
        filters.append(filter)
        return true
    }

    /// Removes a filter that was given in the same way.
    ///
    /// - Parameter filter: The filter.
    /// - Returns: `false` if there is no such filter.
    mutating func remove(_ filter: AddressFilter) -> Bool {
        guard let index = filters.firstIndex(of: filter) else { return false }
        filters.remove(at: index)
        return true
    }

    /// Returns whether a player from an address may not join (`SV_FilterPacket`).
    ///
    /// - Parameters:
    ///   - text: The address with its port. Numbers that are missing count as 0.
    ///   - bansListed: Whether the listed addresses are kept out. If not, only they may join.
    /// - Returns: `true` if the player is refused.
    func isRefused(_ text: String, bansListed: Bool) -> Bool {
        var address = SIMD4<UInt8>.zero
        for (index, part) in text.prefix(while: { $0 != ":" }).split(separator: ".").prefix(4).enumerated() {
            address[index] = UInt8(part) ?? 0
        }
        return filters.contains { $0.matches(address) } == bansListed
    }
}
