import Foundation
import Testing
@testable import HeadroomCore

struct SafetyPolicyTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func policy(low: Bool = false) -> SafetyPolicy {
        SafetyPolicy(now: now, isLowOnSpace: low)
    }

    private func daysAgo(_ days: Double) -> Date {
        now.addingTimeInterval(-days * .day)
    }

    @Test func idleBuildFoldersAreAutomaticSoonerWhenSpaceIsLow() {
        let facts = UsageFacts(lastActivity: daysAgo(3))
        #expect(policy().buildFolder(facts) == .needsApproval("Last used 3 days ago"))
        #expect(policy(low: true).buildFolder(facts) == .automatic)
        #expect(policy().buildFolder(UsageFacts(lastActivity: daysAgo(8))) == .automatic)
    }

    @Test(arguments: [
        UsageFacts(isLocked: true, lastActivity: .distantPast),
        UsageFacts(isInUse: true, lastActivity: .distantPast),
        UsageFacts(isReferenced: true, lastActivity: .distantPast),
        UsageFacts(lastActivity: nil),
    ])
    func protectedFoldersAreNeverRemovable(facts: UsageFacts) {
        for verdict in [
            policy(low: true).buildFolder(facts),
            policy(low: true).worktree(facts, contents: WorktreeContents()),
        ] {
            #expect(!Cleaner.isAllowed(verdict, authority: .automatic))
            #expect(!Cleaner.isAllowed(verdict, authority: .approvedByUser))
        }
    }

    @Test(arguments: [
        WorktreeContents(changedFiles: ["a.swift"]),
        WorktreeContents(localOnlyFiles: [".env"]),
        WorktreeContents(hasUnreachableCommits: true),
        WorktreeContents(hasOperationInProgress: true),
        nil,
    ])
    func worktreesHoldingWorkAreNeverRemovable(contents: WorktreeContents?) {
        let verdict = policy(low: true).worktree(UsageFacts(lastActivity: daysAgo(100)), contents: contents)
        #expect(!Cleaner.isAllowed(verdict, authority: .approvedByUser))
    }

    @Test func finishedWorktreesAlwaysNeedApproval() {
        let verdict = policy(low: true).worktree(UsageFacts(lastActivity: daysAgo(100)), contents: WorktreeContents())
        #expect(!Cleaner.isAllowed(verdict, authority: .automatic))
        #expect(Cleaner.isAllowed(verdict, authority: .approvedByUser))
    }

    @Test func cachesAreOnlyAutomaticWhenSpaceIsLow() {
        #expect(policy(low: true).cache(isInUse: false, age: 0, minimumAge: 0) == .automatic)
        #expect(policy().cache(isInUse: false, age: 0, minimumAge: 0) != .automatic)
        #expect(policy(low: true).cache(isInUse: true, age: .day, minimumAge: 0) != .automatic)
        #expect(policy(low: true).cache(isInUse: false, age: .day, minimumAge: 7 * .day) != .automatic)
    }

    @Test func currentSimulatorRuntimeIsNotOffered() {
        #expect(policy().simulatorRuntime(lastUsed: daysAgo(10), hasNewerVersion: false) == nil)
        #expect(policy().simulatorRuntime(lastUsed: nil, hasNewerVersion: false) == nil)
        #expect(policy().simulatorRuntime(lastUsed: daysAgo(10), hasNewerVersion: true) != nil)
    }

    @Test func lowSpaceStartsBelowTenPercent() {
        #expect(DiskSpace(free: 99, capacity: 1_000).isLow)
        #expect(!DiskSpace(free: 100, capacity: 1_000).isLow)
    }
}
