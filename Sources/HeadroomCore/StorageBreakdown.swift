import Foundation

public struct StorageEntry: Identifiable, Sendable {
    public let id: String
    public let isDirectory: Bool
    public let modified: Date
    public private(set) var bytes: Int64

    public var name: String { (id as NSString).lastPathComponent }

    mutating func add(_ bytes: Int64) {
        self.bytes += bytes
    }

    init(_ entry: FileTree.Entry) {
        id = String(cString: entry.path)
        isDirectory = entry.isDirectory
        modified = entry.modified
        bytes = 0
    }
}

public struct StorageBreakdown: Sendable {
    public static let largeFileThreshold: Int64 = 100_000_000

    public let entries: [StorageEntry]
    public let largeFiles: [StorageEntry]
    public let complete: Bool
    public let allocated: Int64

    public init(path: String) {
        var groups: [StorageEntry] = []
        var files: [StorageEntry] = []
        var linked = Set<ino_t>()
        let complete = FileTree.walk(path) { entry in
            guard entry.depth > 0 else { return }
            if entry.depth == 1 { groups.append(StorageEntry(entry)) }
            guard !entry.isDirectory, !groups.isEmpty else { return }
            if entry.info.st_nlink > 1 && !linked.insert(entry.info.st_ino).inserted { return }
            groups[groups.count - 1].add(entry.allocatedBytes)
            if entry.allocatedBytes >= Self.largeFileThreshold {
                var file = StorageEntry(entry)
                file.add(entry.allocatedBytes)
                files.append(file)
            }
        }
        self.complete = complete
        entries = groups.filter { $0.bytes > 0 }.sorted(by: Self.bySize)
        largeFiles = files.sorted(by: Self.bySize)
        allocated = entries.reduce(0) { $0 + $1.bytes }
    }

    private static func bySize(_ lhs: StorageEntry, _ rhs: StorageEntry) -> Bool {
        lhs.bytes == rhs.bytes ? lhs.id < rhs.id : lhs.bytes > rhs.bytes
    }
}
