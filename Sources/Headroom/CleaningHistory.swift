import Foundation

struct CleaningRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    let title: String
    let bytes: Int64
}

struct CleaningHistory {
    private static let key = "cleaningHistory"
    private static let limit = 50

    private let defaults: UserDefaults
    private(set) var records: [CleaningRecord]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        records = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([CleaningRecord].self, from: $0) } ?? []
    }

    var bytesThisWeek: Int64 {
        let weekAgo = Date.now.addingTimeInterval(-7 * 86_400)
        return records.filter { $0.date > weekAgo }.reduce(0) { $0 + $1.bytes }
    }

    mutating func add(title: String, bytes: Int64) {
        let record = CleaningRecord(id: UUID(), date: .now, title: title, bytes: bytes)
        records = Array(([record] + records).prefix(Self.limit))
        defaults.set(try? JSONEncoder().encode(records), forKey: Self.key)
    }
}
