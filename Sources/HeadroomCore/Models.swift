import Foundation

public enum Verdict: Equatable, Sendable {
    case automatic
    case needsApproval(String)
    case leftAlone(String)

    public var reason: String? {
        switch self {
        case .automatic: nil
        case .needsApproval(let reason), .leftAlone(let reason): reason
        }
    }
}

public struct Checkout: Hashable, Sendable {
    public let path: String
    public let gitDirectory: String
    public let mainCheckoutPath: String
    public let isLocked: Bool

    public var isLinkedWorktree: Bool { path != mainCheckoutPath }

    public var displayName: String {
        let name = (path as NSString).lastPathComponent
        guard isLinkedWorktree else { return name }
        let repository = (mainCheckoutPath as NSString).lastPathComponent
        return name == repository ? "\(repository) worktree" : "\(repository) / \(name)"
    }
}

public struct CleanupItem: Identifiable, Sendable {
    public enum Target: Sendable {
        case protectedCheckout
        case buildFolder(BuildFolder, Checkout)
        case worktree(Checkout)
        case cache(CacheRule)
        case simulatorRuntime(identifier: String)
    }

    public let id: String
    public let title: String
    public let subtitle: String
    public let bytes: Int64
    public let verdict: Verdict
    public let target: Target
    public var canBatch: Bool {
        guard Cleaner.isAllowed(verdict, authority: .approvedByUser) else { return false }
        switch target {
        case .buildFolder, .cache: return true
        case .protectedCheckout, .worktree, .simulatorRuntime: return false
        }
    }

    public var isUnmeasured: Bool {
        if case .protectedCheckout = target { return true }
        return false
    }

    static func protectedCheckout(_ checkout: Checkout, reason: String) -> Self {
        CleanupItem(id: checkout.path, title: checkout.displayName,
                    subtitle: checkout.isLinkedWorktree ? "Worktree" : "Repository",
                    bytes: 0, verdict: .leftAlone(reason), target: .protectedCheckout)
    }

    let identity: FileFacts.DirectoryIdentity?

    init(id: String, title: String, subtitle: String, bytes: Int64, verdict: Verdict, target: Target) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.bytes = bytes
        self.verdict = verdict
        self.target = target
        self.identity = id.hasPrefix("/") ? FileFacts.directoryIdentity(id) : nil
    }
}

public struct ScanReport: Sendable {
    public let date: Date
    public let isLowOnSpace: Bool
    public let items: [CleanupItem]

    public var automatic: [CleanupItem] {
        items.filter { $0.verdict == .automatic }
    }

    public var needingApproval: [CleanupItem] {
        items.filter { if case .needsApproval = $0.verdict { true } else { false } }
    }

    public var leftAlone: [CleanupItem] {
        items.filter { if case .leftAlone = $0.verdict { true } else { false } }
    }
}

public extension Array where Element == CleanupItem {
    var totalBytes: Int64 { reduce(0) { $0 + $1.bytes } }
}
