// SPDX-License-Identifier: GPL-2.0-or-later
// FS_Path_f, FS_Link_f and FS_Dir_f of id's qcommon/files.c.
public import Quake2Commands

/// A console command that the file system runs.
///
/// ```swift
/// for command in FileSystemCommand.allCases { interpreter.register(command.rawValue, handler: .files(command)) }
/// ```
public enum FileSystemCommand: String, CaseIterable, Sendable {
    /// Shows the search path and the links.
    case path

    /// Makes, changes or removes a link.
    case link

    /// Lists the loose files of every folder in the search path.
    case dir
}

extension GameFileSystem {
    /// Runs one of the file system's commands.
    ///
    /// What it prints comes with the next ``takeOutput()``.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - line: Its arguments.
    public mutating func run(_ command: FileSystemCommand, _ line: CommandLine) {
        switch command {
        case .path: output += searchPathText
        case .link: runLink(line)
        case .dir: output += directoryText(pattern: line.arguments.count == 1 ? "*.*" : line[1])
        }
    }

    /// The search path and the links, as the command `path` prints them.
    private var searchPathText: String {
        let lines = [gameElements, baseElements].map { elements in
            elements.map { element in
                guard case .archive(let archive) = element else { return element.label + "\n" }
                return "\(archive.label) (\(archive.fileCount) files)\n"
            }.joined()
        }
        return "Current search path:\n" + lines.joined(separator: "----------\n") + "\nLinks:\n"
            + links.map { "\($0.start) : \($0.target)\n" }.joined()
    }

    /// Runs the command `link` (`FS_Link_f`).
    ///
    /// - Parameter line: The command: the start of the names, then what takes its place, or an empty word to remove it.
    private mutating func runLink(_ line: CommandLine) {
        guard line.arguments.count == 3 else {
            output += "USAGE: link <from> <to>\n"
            return
        }
        let (start, target) = (line[1], line[2])
        let index = links.firstIndex { $0.start == start }
        if target.isEmpty {
            // With no such link, id's code made one that leads nowhere (bug B-2.7).
            if let index { links.remove(at: index) }
        } else if FileLink.location(of: target, in: folders) == nil {
            output += "link: \(target) is outside the game's folders\n"
        } else if let index {
            links[index].target = target
        } else {
            links.insert(FileLink(start: start, target: target), at: 0)
        }
    }

    /// Returns what the command `dir` prints (`FS_Dir_f`).
    ///
    /// - Parameter pattern: The pattern, which can begin with a folder.
    /// - Returns: The names in each folder of the search path, or a message if the pattern leads out of them.
    private func directoryText(pattern: String) -> String {
        guard let listings = listings(matching: pattern, kind: .everything) else {
            return "dir: only the game's folders can be listed\n"
        }
        return listings.map { listing in
            "Directory of \(listing.label)/\(listing.pattern)\n----\n" + listing.names.map { $0 + "\n" }.joined() + "\n"
        }.joined()
    }
}
