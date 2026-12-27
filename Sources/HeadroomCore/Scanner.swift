import Foundation

public struct Scanner: Sendable {
    let home: String

    public init(home: String = NSHomeDirectory()) {
        self.home = home
    }

    public func scan(now: Date = Date()) -> ScanReport? {
        guard let space = DiskSpace.current(for: home), let inspector = inspector() else { return nil }
        let policy = SafetyPolicy(now: now, isLowOnSpace: space.isLow)
        let candidates = inspector.checkouts.concurrentFlatMap {
            checkoutItems($0, inspector: inspector, policy: policy)
        } + CacheRule.all(home: home).concurrentFlatMap {
            [cacheItem($0, inspector: inspector, policy: policy)]
        } + runtimeItems(policy)
        let items = candidates
            .filter {
                if case .cache = $0.target { return $0.bytes >= SafetyPolicy.minimumReclaimableBytes }
                return true
            }
            .sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes }
        return ScanReport(date: now, isLowOnSpace: space.isLow, items: items)
    }

    func currentVerdict(for target: CleanupItem.Target, now: Date = Date()) -> Verdict? {
        guard let space = DiskSpace.current(for: home), let inspector = inspector() else { return nil }
        let policy = SafetyPolicy(now: now, isLowOnSpace: space.isLow)
        switch target {
        case .protectedCheckout:
            return nil
        case .buildFolder(let folder, let checkout):
            guard inspector.checkouts.contains(checkout),
                  FileFacts.isLocalDirectory(folder.path, under: checkout.path),
                  folder.kind.isConfirmed(at: folder.path),
                  Git.isGenerated(folder, in: checkout) else { return nil }
            let checkoutFacts = inspector.facts(for: checkout)
            return policy.buildFolder(inspector.facts(for: folder, in: checkout, checkoutFacts: checkoutFacts))
        case .worktree(let checkout):
            guard inspector.checkouts.contains(checkout), checkout.isLinkedWorktree else { return nil }
            return policy.worktree(inspector.facts(for: checkout), contents: Git.contents(of: checkout))
        case .cache(let rule):
            guard CacheRule.all(home: home).contains(rule) else { return nil }
            return verdict(for: rule, inspector: inspector, policy: policy)
        case .simulatorRuntime(let identifier):
            return runtimeItems(policy).first { $0.id == identifier }?.verdict
        }
    }

    private func inspector() -> UsageInspector? {
        guard let processes = RunningProcesses.current() else { return nil }
        return UsageInspector(
            checkouts: CheckoutDiscovery(home: home).checkouts(),
            processes: processes,
            installedTools: .installedTools(home: home)
        )
    }

    private func checkoutItems(_ checkout: Checkout, inspector: UsageInspector, policy: SafetyPolicy) -> [CleanupItem] {
        let facts = inspector.facts(for: checkout)
        if case .leftAlone(let reason) = policy.buildFolder(facts) {
            return [.protectedCheckout(checkout, reason: reason)]
        }
        let folders = BuildFolder.find(in: checkout).compactMap { folder -> CleanupItem? in
            let bytes = DiskMeasure.reclaimableBytes(at: folder.path)
            guard bytes >= SafetyPolicy.minimumReclaimableBytes,
                  Git.isGenerated(folder, in: checkout) else { return nil }
            return CleanupItem(
                id: folder.path,
                title: checkout.displayName,
                subtitle: folder.kind.rawValue,
                bytes: bytes,
                verdict: policy.buildFolder(inspector.facts(for: folder, in: checkout, checkoutFacts: facts)),
                target: .buildFolder(folder, checkout)
            )
        }
        guard checkout.isLinkedWorktree else { return folders }
        let verdict = policy.worktree(facts, contents: Git.contents(of: checkout))
        if case .leftAlone(let reason) = verdict {
            return folders + [.protectedCheckout(checkout, reason: reason)]
        }
        let worktree = CleanupItem(
            id: checkout.path,
            title: checkout.displayName,
            subtitle: "Finished worktree",
            bytes: DiskMeasure.reclaimableBytes(at: checkout.path, skippingFoldersNamed: BuildFolder.folderNames),
            verdict: verdict,
            target: .worktree(checkout)
        )
        return folders + [worktree]
    }

    private func cacheItem(_ rule: CacheRule, inspector: UsageInspector, policy: SafetyPolicy) -> CleanupItem {
        CleanupItem(
            id: rule.path,
            title: rule.title,
            subtitle: (rule.path as NSString).abbreviatingWithTildeInPath,
            bytes: DiskMeasure.reclaimableBytes(at: rule.path),
            verdict: verdict(for: rule, inspector: inspector, policy: policy),
            target: .cache(rule)
        )
    }

    private func verdict(for rule: CacheRule, inspector: UsageInspector, policy: SafetyPolicy) -> Verdict {
        if rule.review != nil, inspector.processes.isRunning(anyOf: rule.blockingCommands) {
            return .leftAlone("Quit the app or finish active builds, then scan again")
        }
        return policy.cache(
            isInUse: inspector.isInUse(rule),
            age: FileFacts.latestModification(in: rule.path, depth: 1).map(policy.now.timeIntervalSince),
            minimumAge: rule.minimumAge, review: rule.review
        )
    }

    private func runtimeItems(_ policy: SafetyPolicy) -> [CleanupItem] {
        let runtimes = SimulatorRuntime.installed().filter(\.deletable)
        return runtimes.compactMap { runtime in
            let hasNewerVersion = runtimes.contains { runtime.isOlder(than: $0) }
            guard let verdict = policy.simulatorRuntime(lastUsed: runtime.lastUsedAt, hasNewerVersion: hasNewerVersion)
            else { return nil }
            return CleanupItem(
                id: runtime.identifier,
                title: runtime.title,
                subtitle: "Simulator runtime",
                bytes: runtime.sizeBytes,
                verdict: verdict,
                target: .simulatorRuntime(identifier: runtime.identifier)
            )
        }
    }
}
