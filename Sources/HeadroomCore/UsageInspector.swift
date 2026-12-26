import Foundation

struct UsageInspector: Sendable {
    let checkouts: [Checkout]
    let processes: RunningProcesses
    let installedTools: PathReferences

    func facts(for folder: BuildFolder, in checkout: Checkout, checkoutFacts: UsageFacts) -> UsageFacts {
        let folderActivity = FileFacts.latestModification(in: folder.path, depth: 2)
        let dependents = folder.kind.isResolvedFromNestedWorktrees && !checkout.isLinkedWorktree
            ? checkouts.filter { $0.mainCheckoutPath == checkout.path && $0.isLinkedWorktree }
            : []
        let allFacts = [checkoutFacts] + dependents.map(facts)
        guard folderActivity != nil, allFacts.allSatisfy({ $0.lastActivity != nil }) else {
            return UsageFacts(lastActivity: nil)
        }
        return allFacts.reduce(into: UsageFacts(lastActivity: folderActivity)) { combined, facts in
            combined.isLocked = combined.isLocked || facts.isLocked
            combined.isInUse = combined.isInUse || facts.isInUse
            combined.isReferenced = combined.isReferenced || facts.isReferenced
            combined.lastActivity = [combined.lastActivity, facts.lastActivity].compactMap { $0 }.max()
        }
    }

    func facts(for checkout: Checkout) -> UsageFacts {
        let nested = checkouts.map(\.path).filter { $0 != checkout.path && $0.isInside(checkout.path) }
        let locked = checkout.isLocked || FileFacts.exists(checkout.gitDirectory.appendingPath("locked"))
        let inUse = processes.references.mention(checkout.path, ignoring: nested)
        let referenced = installedTools.mention(checkout.path, ignoring: nested)
        return UsageFacts(isLocked: locked, isInUse: inUse, isReferenced: referenced,
                          lastActivity: locked || inUse || referenced ? nil : lastActivity(in: checkout))
    }

    func isInUse(_ rule: CacheRule) -> Bool {
        processes.isRunning(anyOf: rule.blockingCommands) || processes.references.mention(rule.path)
            || installedTools.mention(rule.path)
    }

    private func lastActivity(in checkout: Checkout) -> Date? {
        guard let changed = Git.changedFiles(in: checkout) else { return nil }
        let paths = ["HEAD", "index", "logs/HEAD"].map(checkout.gitDirectory.appendingPath)
            + changed.map(checkout.path.appendingPath)
        return paths.compactMap(FileFacts.modified).max()
    }
}
