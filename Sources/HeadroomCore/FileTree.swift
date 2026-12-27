import Foundation

enum FileTree {
    struct Entry {
        let path: UnsafePointer<CChar>
        let depth: Int
        let info: stat

        var isDirectory: Bool { info.st_mode & S_IFMT == S_IFDIR }
        var allocatedBytes: Int64 { Int64(info.st_blocks) * 512 }
        var modified: Date { Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec)) }
    }

    static func walk(_ path: String, skipping skipped: Set<String> = [],
                     visit: (Entry) -> Void) -> Bool {
        guard let root = strdup(path) else { return false }
        defer { free(root) }
        var roots: [UnsafeMutablePointer<CChar>?] = [root, nil]
        guard let stream = fts_open(&roots, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return false }
        defer { fts_close(stream) }
        var complete = true
        while !Task.isCancelled {
            errno = 0
            guard let pointer = fts_read(stream) else { return complete && errno == 0 }
            let item = pointer.pointee
            switch Int32(item.fts_info) {
            case FTS_ERR, FTS_DNR, FTS_NS:
                complete = false
            case FTS_D, FTS_F:
                guard let info = item.fts_statp, let path = item.fts_accpath else {
                    complete = false
                    continue
                }
                let entry = Entry(path: UnsafePointer(path), depth: Int(item.fts_level), info: info.pointee)
                if entry.isDirectory, !skipped.isEmpty,
                   skipped.contains((String(cString: path) as NSString).lastPathComponent) {
                    fts_set(stream, pointer, FTS_SKIP)
                } else {
                    visit(entry)
                }
            default:
                continue
            }
        }
        return false
    }
}
