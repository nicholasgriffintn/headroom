import Foundation

public struct DiskSpace: Equatable, Sendable {
    public let free: Int64
    public let capacity: Int64

    public init(free: Int64, capacity: Int64) {
        self.free = free
        self.capacity = capacity
    }

    public var isLow: Bool { capacity > 0 && free * 10 < capacity }
    public var usedFraction: Double {
        capacity > 0 ? 1 - Double(free) / Double(capacity) : 0
    }

    public static func current(for path: String = NSHomeDirectory()) -> DiskSpace? {
        var info = statfs()
        guard statfs(path, &info) == 0 else { return nil }
        let blockSize = Int64(info.f_bsize)
        return DiskSpace(
            free: Int64(info.f_bavail) * blockSize,
            capacity: Int64(info.f_blocks) * blockSize
        )
    }
}

public enum DiskMeasure {
    private struct FileIdentity: Hashable {
        let device: dev_t
        let inode: ino_t
    }

    public static func reclaimableBytes(at path: String, skippingFoldersNamed skipped: Set<String> = []) -> Int64 {
        var total: Int64 = 0
        var linksSeen: [FileIdentity: Int] = [:]
        let complete = FileTree.walk(path, skipping: skipped) { entry in
            guard !entry.isDirectory else { return }
            let info = entry.info
            if info.st_nlink > 1 {
                let identity = FileIdentity(device: info.st_dev, inode: info.st_ino)
                linksSeen[identity, default: 0] += 1
                guard linksSeen[identity] == Int(info.st_nlink) else { return }
            }
            total += privateBytes(entry.path)
        }
        return complete ? total : 0
    }

    private static func privateBytes(_ path: UnsafePointer<CChar>) -> Int64 {
        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.forkattr = attrgroup_t(ATTR_CMNEXT_PRIVATESIZE)
        let sizeOffset = MemoryLayout<UInt32>.size
        return withUnsafeTemporaryAllocation(byteCount: 16, alignment: 8) { buffer in
            let options = UInt32(FSOPT_NOFOLLOW) | UInt32(FSOPT_ATTR_CMN_EXTENDED)
            guard getattrlist(path, &request, buffer.baseAddress!, buffer.count, options) == 0 else { return 0 }
            return buffer.loadUnaligned(fromByteOffset: sizeOffset, as: Int64.self)
        }
    }
}
