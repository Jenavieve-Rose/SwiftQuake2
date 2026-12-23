// SPDX-License-Identifier: GPL-2.0-or-later
// Huff1TableInit and Huff1Decompress of id's client/cl_cin.c.

/// The codes that a film's pixels are packed with: a set of its own for each colour that can come before a pixel.
///
/// The file has no codes, but how often each pixel follows each other one. Both sides make the same trees from that,
/// so the order in which equal counts are joined matters.
///
/// ```swift
/// let pixels = tables.unpack(packed, count: 320 * 240)
/// ```
struct HuffmanTables: Sendable {
    /// The size in a file: 256 counts for each of 256 pixels in front.
    static let byteCount = 256 * 256

    /// The number of bits that a step of unpacking looks at.
    private static let stepBits = 8

    /// The number of nodes in a tree, with the 256 pixels at its ends.
    private static let nodeCount = 512

    /// The two children of each node, tree after tree.
    ///
    /// A child below 256 is a pixel.
    private let children: [Int]

    /// Where the next eight bits lead to from the top of each tree: a node or a pixel in the lowest nine bits, and the
    /// number of bits it took above them.
    private let steps: [Int]

    /// Makes the trees.
    ///
    /// - Parameter counts: The 65,536 counts. The first 256 say what comes after a pixel of 0.
    init(counts: [UInt8]) {
        var children = Array(repeating: 0, count: 256 * Self.nodeCount * 2)
        // The top of each tree.
        var roots: [Int] = []
        for tree in 0..<256 {
            let nodes = Self.nodes(for: counts[tree * 256..<(tree + 1) * 256])
            for (index, node) in nodes.enumerated() {
                let place = (tree * Self.nodeCount + 256 + index) * 2
                children[place] = node.0
                children[place + 1] = node.1
            }
            // A pixel that nothing follows, or always the same one, has no tree. id's code then took a bit and
            // went to pixel 0 through a number that it had never set.
            roots.append(255 + nodes.count)
        }
        var steps: [Int] = []
        steps.reserveCapacity(256 << Self.stepBits)
        for tree in 0..<256 {
            for bits in 0..<1 << Self.stepBits {
                var node = roots[tree]
                var length = 0
                repeat {
                    node = children[(tree * Self.nodeCount + node) * 2 + (bits >> length & 1)]
                    length += 1
                } while node >= 256 && length < Self.stepBits
                steps.append(node | length << 9)
            }
        }
        self.children = children
        self.steps = steps
    }

    /// Joins pixels into a tree, the rarest first (`Huff1TableInit`, `SmallestNode1`).
    ///
    /// - Parameter counts: How often each pixel comes.
    /// - Returns: The two children of each node, the top of the tree last. A child from 256 up is a node before it.
    private static func nodes(for counts: ArraySlice<UInt8>) -> [(Int, Int)] {
        // Of two equal counts id's code takes the lower number, and pixels come before nodes. Nodes are made in the
        // order of their counts, so the smallest one left is always the first of either list.
        var leafs = counts.enumerated().filter { $0.element > 0 }.map { (number: $0.offset, count: Int($0.element)) }
        leafs.sort { ($0.count, $0.number) < ($1.count, $1.number) }
        var nodes: [(Int, Int)] = []
        var nodeCounts: [Int] = []
        var (nextLeaf, nextNode) = (0, 0)
        while nodes.count + 1 < leafs.count {
            var pair: [Int] = []
            var sum = 0
            for _ in 0..<2 {
                let isLeaf =
                    nextNode == nodeCounts.count
                    || nextLeaf < leafs.count && leafs[nextLeaf].count <= nodeCounts[nextNode]
                if isLeaf {
                    pair.append(leafs[nextLeaf].number)
                    sum += leafs[nextLeaf].count
                    nextLeaf += 1
                } else {
                    pair.append(256 + nextNode)
                    sum += nodeCounts[nextNode]
                    nextNode += 1
                }
            }
            nodes.append((pair[0], pair[1]))
            nodeCounts.append(sum)
        }
        return nodes
    }

    /// Unpacks pixels (`Huff1Decompress`).
    ///
    /// - Parameters:
    ///   - packed: The packed pixels, whose first bit is the lowest of the first byte.
    ///   - count: The number of pixels.
    /// - Returns: The pixels, or `nil` if there are too few bits. id's code read on past them (bug B-3.5).
    func unpack(_ packed: [UInt8], count: Int) -> [UInt8]? {
        var pixels: [UInt8] = []
        pixels.reserveCapacity(count)
        var position = 0
        // The bits that were read and not used yet, the next one lowest.
        var bits = 0
        var bitCount = 0
        var previous = 0
        while pixels.count < count {
            while bitCount <= 48, position < packed.count {
                bits |= Int(packed[position]) << bitCount
                bitCount += 8
                position += 1
            }
            let step = steps[previous << Self.stepBits | bits & 0xFF]
            var node = step & 0x1FF
            bits >>= step >> 9
            bitCount -= step >> 9
            while node >= 256 {
                node = children[(previous * Self.nodeCount + node) * 2 + (bits & 1)]
                bits >>= 1
                bitCount -= 1
            }
            guard bitCount >= 0 else { return nil }
            pixels.append(UInt8(truncatingIfNeeded: node))
            previous = node
        }
        return pixels
    }
}
