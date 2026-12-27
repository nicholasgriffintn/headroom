import Foundation
import Testing
@testable import HeadroomCore

struct ReviewTests {
    @Test func extraCachesStayManualEvenOnAFullDisk() {
        let policy = SafetyPolicy(now: .now, isLowOnSpace: true)
        let rules = ReviewCaches.rules(home: "/nonexistent")
        #expect(!rules.isEmpty)
        for rule in rules {
            let verdict = policy.cache(isInUse: false, age: 90 * .day, minimumAge: rule.minimumAge, review: rule.review)
            #expect(!Cleaner.isAllowed(verdict, authority: .automatic))
            #expect(Cleaner.isAllowed(verdict, authority: .approvedByUser))
            let busy = policy.cache(isInUse: true, age: 90 * .day, minimumAge: rule.minimumAge, review: rule.review)
            #expect(!Cleaner.isAllowed(busy, authority: .approvedByUser))
        }
    }

    @Test func runningBrowserWithSpacesInItsNameIsDetected() {
        let apps = RunningProcesses(commandLines: [
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome --profile-directory=Default"
        ], workingDirectories: [])
        #expect(apps.isRunning(anyOf: ["Google Chrome"]))
        #expect(!apps.isRunning(anyOf: ["Chromium"]))
    }

    @Test func latestPlaywrightVersionIsKeptPerBrowser() {
        let installed = ["chromium-99", "chromium-1200", "firefox-300", "firefox-310", "chromium_headless_shell-98",
                         "webkit-44", "chromium-unknown", "chromium--1", ".links", "other-300"]
        #expect(ReviewCaches.olderBrowsers(installed).sorted() == ["chromium-99", "firefox-300"])
    }

    @Test func bulkCleanupExcludesWorktreesRuntimesAndProtectedItems() {
        let checkout = Checkout(path: "/work/tree", gitDirectory: "/work/main/.git/worktrees/tree",
                                mainCheckoutPath: "/work/main", isLocked: false)
        let cache = CacheRule("Downloads", "/cache")
        let approval = Verdict.needsApproval("Review")
        func item(_ target: CleanupItem.Target, _ verdict: Verdict) -> CleanupItem {
            CleanupItem(id: "candidate", title: "", subtitle: "", bytes: 10, verdict: verdict, target: target)
        }
        #expect(item(.cache(cache), approval).canBatch)
        #expect(!item(.worktree(checkout), approval).canBatch)
        #expect(!item(.simulatorRuntime(identifier: "runtime"), approval).canBatch)
        #expect(!item(.cache(cache), .leftAlone("Busy")).canBatch)
    }
}
