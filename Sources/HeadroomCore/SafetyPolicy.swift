import Foundation

extension TimeInterval {
    static let day: TimeInterval = 86_400
}

public struct UsageFacts: Equatable, Sendable {
    public var isLocked: Bool
    public var isInUse: Bool
    public var isReferenced: Bool
    public var lastActivity: Date?

    public init(isLocked: Bool = false, isInUse: Bool = false, isReferenced: Bool = false, lastActivity: Date?) {
        self.isLocked = isLocked
        self.isInUse = isInUse
        self.isReferenced = isReferenced
        self.lastActivity = lastActivity
    }
}

public struct SafetyPolicy: Sendable {
    public static let minimumReclaimableBytes: Int64 = 100_000_000
    static let worktreeIdleTime: TimeInterval = 14 * .day
    static let runtimeIdleTime: TimeInterval = 90 * .day

    public let now: Date
    public let isLowOnSpace: Bool

    public init(now: Date, isLowOnSpace: Bool) {
        self.now = now
        self.isLowOnSpace = isLowOnSpace
    }

    var buildFolderIdleTime: TimeInterval { isLowOnSpace ? 2 * .day : 7 * .day }

    public func buildFolder(_ facts: UsageFacts) -> Verdict {
        if let reason = blockingReason(facts) { return .leftAlone(reason) }
        guard let lastActivity = facts.lastActivity else { return .leftAlone("Couldn't tell when it was last used") }
        let idleTime = now.timeIntervalSince(lastActivity)
        return idleTime >= buildFolderIdleTime ? .automatic : .needsApproval(Self.lastUsed(idleTime))
    }

    public func worktree(_ facts: UsageFacts, contents: @autoclosure () -> WorktreeContents?) -> Verdict {
        if let reason = blockingReason(facts) { return .leftAlone(reason) }
        guard let lastActivity = facts.lastActivity else { return .leftAlone("Couldn't read its Git state") }
        let idleTime = now.timeIntervalSince(lastActivity)
        guard idleTime >= Self.worktreeIdleTime else { return .leftAlone(Self.lastUsed(idleTime)) }
        guard let contents = contents() else { return .leftAlone("Couldn't verify its Git state") }
        if contents.hasOperationInProgress { return .leftAlone("Has a rebase or merge in progress") }
        if !contents.changedFiles.isEmpty { return .leftAlone("Has uncommitted changes") }
        if contents.hasUnreachableCommits { return .leftAlone("Has commits that aren't on any branch") }
        if let file = contents.localOnlyFiles.first { return .leftAlone("Has local-only files, such as \(file)") }
        return .needsApproval("\(Self.lastUsed(idleTime)). No uncommitted work, and its branch is kept")
    }

    public func cache(isInUse: Bool, age: TimeInterval?, minimumAge: TimeInterval,
                      review: String? = nil) -> Verdict {
        if isInUse { return .leftAlone("In use right now") }
        guard let age, age >= minimumAge else { return .leftAlone("Too recent") }
        if let review { return .needsApproval(review) }
        return isLowOnSpace ? .automatic : .needsApproval("Speeds up installs. Cleared when space is low")
    }

    public func simulatorRuntime(lastUsed: Date?, hasNewerVersion: Bool) -> Verdict? {
        if hasNewerVersion { return .needsApproval("You have a newer version. Xcode can download it again") }
        guard let lastUsed, now.timeIntervalSince(lastUsed) >= Self.runtimeIdleTime else { return nil }
        return .needsApproval("\(Self.lastUsed(now.timeIntervalSince(lastUsed))). Xcode can download it again")
    }

    private func blockingReason(_ facts: UsageFacts) -> String? {
        if facts.isLocked { return "Locked by a coding session" }
        if facts.isInUse { return "In use right now" }
        if facts.isReferenced { return "An installed tool or launch agent points here" }
        return nil
    }

    private static func lastUsed(_ idleTime: TimeInterval) -> String {
        switch Int(idleTime / .day) {
        case ...0: "Used today"
        case 1: "Used yesterday"
        case let days: "Last used \(days) days ago"
        }
    }
}
