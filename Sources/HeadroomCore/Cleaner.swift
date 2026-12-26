import Foundation

public struct Cleaner: Sendable {
    public enum Authority: Sendable {
        case automatic
        case approvedByUser
    }

    let scanner: Scanner
    let holdingFolder: HoldingFolder

    public init(scanner: Scanner = Scanner(), holdingFolder: HoldingFolder = HoldingFolder()) {
        self.scanner = scanner
        self.holdingFolder = holdingFolder
    }

    public func clean(_ item: CleanupItem, authority: Authority) -> Bool {
        if case .simulatorRuntime = item.target {
            guard authority == .approvedByUser else { return false }
        } else {
            guard let identity = item.identity, FileFacts.directoryIdentity(item.id) == identity else { return false }
        }
        guard Self.isAllowed(item.verdict, authority: authority),
              let verdict = scanner.currentVerdict(for: item.target),
              Self.isAllowed(verdict, authority: authority),
              item.verdict != .automatic || verdict == .automatic else { return false }
        return switch item.target {
        case .protectedCheckout: false
        case .buildFolder(let folder, _): holdingFolder.remove(folder.path, expected: item.identity)
        case .cache(let rule): holdingFolder.remove(rule.path, expected: item.identity)
        case .worktree(let checkout): Git.removeWorktree(checkout)
        case .simulatorRuntime(let identifier): SimulatorRuntime.delete(identifier)
        }
    }

    public static func isAllowed(_ verdict: Verdict, authority: Authority) -> Bool {
        switch (verdict, authority) {
        case (.automatic, _), (.needsApproval, .approvedByUser): true
        case (.needsApproval, .automatic), (.leftAlone, _): false
        }
    }
}

public struct HoldingFolder: Sendable {
    let path: String
    let home: String

    public init(home: String = NSHomeDirectory()) {
        self.home = home
        path = home.appendingPath("Library/Application Support/Headroom/Removing")
    }

    func remove(_ target: String, expected: FileFacts.DirectoryIdentity? = nil) -> Bool {
        let files = FileManager.default
        guard FileFacts.isLocalDirectory(target, under: home),
              (try? files.createDirectory(atPath: path, withIntermediateDirectories: true)) != nil,
              FileFacts.isLocalDirectory(path, under: home) else { return false }
        let held = path.appendingPath(UUID().uuidString)
        if let expected, FileFacts.directoryIdentity(target) != expected { return false }
        guard renamex_np(target, held, UInt32(RENAME_EXCL)) == 0 else { return false }
        return (try? files.removeItem(atPath: held)) != nil
    }

    public func finishInterruptedRemovals() {
        guard FileFacts.isLocalDirectory(path, under: home) else { return }
        for name in FileFacts.children(path) where UUID(uuidString: name) != nil {
            try? FileManager.default.removeItem(atPath: path.appendingPath(name))
        }
    }
}
