import Foundation

struct SimulatorRuntime: Decodable, Sendable {
    let identifier: String
    let version: String
    let platformIdentifier: String
    let sizeBytes: Int64
    let deletable: Bool
    let lastUsedAt: Date?

    var title: String {
        let platforms = [
            "iphonesimulator": "iOS", "watchsimulator": "watchOS",
            "appletvsimulator": "tvOS", "xrsimulator": "visionOS",
        ]
        let platform = platformIdentifier.split(separator: ".").last.map(String.init) ?? platformIdentifier
        return "\(platforms[platform] ?? platform) \(version) simulator"
    }

    func isOlder(than other: SimulatorRuntime) -> Bool {
        platformIdentifier == other.platformIdentifier
            && version.compare(other.version, options: .numeric) == .orderedAscending
    }

    static func installed() -> [SimulatorRuntime] {
        guard let list = Command.run("/usr/bin/xcrun", ["simctl", "runtime", "list", "-j"]), list.succeeded
        else { return [] }
        return (try? parse(Data(list.output.utf8))) ?? []
    }

    static func parse(_ data: Data) throws -> [SimulatorRuntime] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return Array(try decoder.decode([String: SimulatorRuntime].self, from: data).values)
    }

    static func delete(_ identifier: String) -> Bool {
        Command.run("/usr/bin/xcrun", ["simctl", "runtime", "delete", identifier], timeout: 600)?.succeeded ?? false
    }
}
