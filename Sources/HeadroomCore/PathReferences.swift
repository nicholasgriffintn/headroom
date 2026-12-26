import Foundation

public struct PathReferences: Sendable {
    private let texts: [String]

    public init(_ texts: [String]) {
        self.texts = texts.map(\.contiguous)
    }

    public func mention(_ path: String, ignoring nestedPaths: [String] = []) -> Bool {
        let path = path.contiguous
        let nestedFirst = nestedPaths.map(\.contiguous).sorted { $0.count > $1.count }
        return texts.contains { text in
            guard text.contains(path) else { return false }
            let remaining = nestedFirst.reduce(text) { Self.removing($1, from: $0) }
            return !Self.matches(of: path, in: remaining).isEmpty
        }
    }

    private static func removing(_ path: String, from text: String) -> String {
        matches(of: path, in: text).reversed().reduce(into: text) { result, range in
            result.replaceSubrange(range, with: "\u{0}")
        }
    }

    private static func matches(of path: String, in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        var start = text.startIndex
        while let range = text.range(of: path, options: .literal, range: start..<text.endIndex) {
            if range.upperBound == text.endIndex || !isNameCharacter(text[range.upperBound]) {
                found.append(range)
            }
            start = range.upperBound
        }
        return found
    }

    private static func isNameCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || "-_.".contains(character)
    }
}

private extension String {
    var contiguous: String { String(decoding: Array(utf8), as: UTF8.self) }
}

public extension PathReferences {
    static func installedTools(home: String) -> PathReferences {
        let launchAgents = home.appendingPath("Library/LaunchAgents")
        let configuration = FileFacts.children(launchAgents).map(launchAgents.appendingPath) + [
            home.appendingPath(".claude/settings.json"),
            home.appendingPath("Library/Application Support/Claude/claude_desktop_config.json"),
        ]
        let commandFolders = [
            home.appendingPath(".local/bin"), home.appendingPath("bin"),
            "/usr/local/bin", "/opt/homebrew/bin", "/opt/homebrew/lib/node_modules",
        ]
        let links = commandFolders.flatMap { folder in
            FileFacts.children(folder).compactMap { name -> String? in
                let path = folder.appendingPath(name)
                guard (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil else { return nil }
                return URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            }
        }
        return PathReferences(configuration.compactMap(FileFacts.text) + links)
    }
}
