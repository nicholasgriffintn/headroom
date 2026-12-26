import Foundation

public struct CheckoutDiscovery: Sendable {
    private static let privateFolders = [
        "Applications", "Desktop", "Documents", "Downloads", "Library",
        "Movies", "Music", "Pictures", "Public",
    ]
    private static let searchDepth = 4

    let home: String

    public init(home: String) {
        self.home = home
    }

    public func checkouts() -> [Checkout] {
        let roots = FileFacts.children(home)
            .filter { !$0.hasPrefix(".") && !Self.privateFolders.contains($0) }
            .map(home.appendingPath)
        let found = roots.flatMap { repositories(in: $0, depth: Self.searchDepth) }
        return found.flatMap { [mainCheckout($0)] + linkedWorktrees(of: $0) }
    }

    private func repositories(in directory: String, depth: Int) -> [String] {
        guard isSearchable(directory) else { return [] }
        if FileFacts.isRealDirectory(directory.appendingPath(".git")) { return [directory] }
        guard depth > 1 else { return [] }
        return FileFacts.children(directory)
            .filter { !$0.hasPrefix(".") && $0 != "node_modules" }
            .flatMap { repositories(in: directory.appendingPath($0), depth: depth - 1) }
    }

    private func mainCheckout(_ path: String) -> Checkout {
        Checkout(path: path, gitDirectory: path.appendingPath(".git"), mainCheckoutPath: path, isLocked: false)
    }

    private func linkedWorktrees(of repository: String) -> [Checkout] {
        let registry = repository.appendingPath(".git/worktrees")
        return FileFacts.children(registry).compactMap { name in
            let entry = registry.appendingPath(name)
            guard let link = trimmedText(entry.appendingPath("gitdir")), link.hasSuffix("/.git") else { return nil }
            let path = String(link.dropLast("/.git".count))
            guard FileFacts.isLocalDirectory(path, under: home), !isPrivate(path),
                  trimmedText(link) == "gitdir: \(entry)" else { return nil }
            return Checkout(
                path: path,
                gitDirectory: entry,
                mainCheckoutPath: repository,
                isLocked: FileFacts.exists(entry.appendingPath("locked"))
            )
        }
    }

    private func trimmedText(_ path: String) -> String? {
        FileFacts.text(path)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isSearchable(_ path: String) -> Bool {
        FileFacts.isRealDirectory(path) && FileFacts.device(path) == FileFacts.device(home)
    }

    private func isPrivate(_ path: String) -> Bool {
        Self.privateFolders.contains { path.isInside(home.appendingPath($0)) }
    }
}
