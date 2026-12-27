import Foundation

public struct CacheRule: Hashable, Sendable {
    public let title: String
    public let path: String
    let blockingCommands: [String]
    let minimumAge: TimeInterval
    let review: String?

    init(_ title: String, _ path: String, blockedBy blockingCommands: [String] = [],
         minimumAge: TimeInterval = 0, review: String? = nil) {
        self.title = title
        self.path = path
        self.blockingCommands = blockingCommands
        self.minimumAge = minimumAge
        self.review = review
    }

    static func all(home: String) -> [CacheRule] {
        let caches = home.appendingPath("Library/Caches")
        let xcode = ["Xcode", "xcodebuild", "swift-build", "swift"]
        let single = [
            CacheRule("npm downloads", home.appendingPath(".npm/_cacache"), blockedBy: ["npm install", "npm ci", "npm i"]),
            CacheRule("uv downloads", home.appendingPath(".cache/uv"), blockedBy: ["uv", "uvx"]),
            CacheRule("Homebrew downloads", caches.appendingPath("Homebrew"), blockedBy: ["brew"]),
            CacheRule("Swift package downloads", caches.appendingPath("org.swift.swiftpm"), blockedBy: xcode),
            CacheRule("Cargo downloads", home.appendingPath(".cargo/registry/cache"), blockedBy: ["cargo"]),
            CacheRule("Cargo sources", home.appendingPath(".cargo/registry/src"), blockedBy: ["cargo", "rustc"]),
        ]
        let npx = children(of: home.appendingPath(".npm/_npx")).map {
            CacheRule("npx package", $0, blockedBy: ["npm install"], minimumAge: 7 * .day)
        }
        let derivedData = children(of: home.appendingPath("Library/Developer/Xcode/DerivedData")).map {
            CacheRule("Xcode build data", $0, blockedBy: xcode)
        }
        let updates = children(of: caches).filter { $0.hasSuffix(".ShipIt") }
            .flatMap(children)
            .filter { ($0 as NSString).lastPathComponent.hasPrefix("update.") }
            .map { CacheRule("Old app update", $0, minimumAge: 7 * .day) }
        let rules = single + npx + derivedData + updates + ReviewCaches.rules(home: home)
        return rules.filter { FileFacts.isLocalDirectory($0.path, under: home) }
    }

    private static func children(of path: String) -> [String] {
        FileFacts.children(path).map(path.appendingPath)
    }
}
