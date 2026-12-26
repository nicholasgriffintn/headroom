import Foundation

public enum FileFacts {
    public static func exists(_ path: String) -> Bool {
        information(path) != nil
    }

    public static func isRealDirectory(_ path: String) -> Bool {
        guard let info = information(path) else { return false }
        return info.st_mode & S_IFMT == S_IFDIR
    }

    public static func device(_ path: String) -> dev_t? {
        information(path)?.st_dev
    }

    public static func modified(_ path: String) -> Date? {
        guard let info = information(path) else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec))
    }

    public static func children(_ path: String) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
    }

    public static func text(_ path: String) -> String? {
        guard let info = information(path), info.st_mode & S_IFMT == S_IFREG, info.st_size <= 4_194_304 else {
            return nil
        }
        return try? String(contentsOfFile: path, encoding: .utf8)
    }

    public static func latestModification(in path: String, depth: Int) -> Date? {
        var latest = modified(path)
        guard depth > 0, isRealDirectory(path) else { return latest }
        for child in children(path) {
            let date = latestModification(in: path.appendingPath(child), depth: depth - 1)
            latest = [latest, date].compactMap { $0 }.max()
        }
        return latest
    }

    private static func information(_ path: String) -> stat? {
        var info = stat()
        return lstat(path, &info) == 0 ? info : nil
    }
}

extension String {
    func appendingPath(_ component: String) -> String {
        (self as NSString).appendingPathComponent(component)
    }

    func isInside(_ directory: String) -> Bool {
        self == directory || hasPrefix(directory + "/")
    }
}

extension FileFacts {
    struct DirectoryIdentity: Equatable, Sendable {
        let device: dev_t
        let inode: ino_t
        let created: timespec
        let modified: timespec

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.device == rhs.device && lhs.inode == rhs.inode
                && lhs.created.tv_sec == rhs.created.tv_sec && lhs.created.tv_nsec == rhs.created.tv_nsec
                && lhs.modified.tv_sec == rhs.modified.tv_sec && lhs.modified.tv_nsec == rhs.modified.tv_nsec
        }
    }

    static func directoryIdentity(_ path: String) -> DirectoryIdentity? {
        guard let info = information(path), info.st_mode & S_IFMT == S_IFDIR else { return nil }
        return DirectoryIdentity(device: info.st_dev, inode: info.st_ino,
                                 created: info.st_birthtimespec, modified: info.st_mtimespec)
    }

    static func isLocalDirectory(_ path: String, under root: String) -> Bool {
        guard path.hasPrefix(root + "/"), let device = device(root) else { return false }
        var directory = root
        for component in path.dropFirst(root.count + 1).split(separator: "/", omittingEmptySubsequences: false) {
            guard !component.isEmpty, component != ".", component != ".." else { return false }
            directory = directory.appendingPath(String(component))
            guard directoryIdentity(directory)?.device == device else { return false }
        }
        return true
    }
}
