import Foundation

public struct WorktreeContents: Equatable, Sendable {
    public var changedFiles: [String]
    public var localOnlyFiles: [String]
    public var hasUnreachableCommits: Bool
    public var hasOperationInProgress: Bool

    public init(
        changedFiles: [String] = [],
        localOnlyFiles: [String] = [],
        hasUnreachableCommits: Bool = false,
        hasOperationInProgress: Bool = false
    ) {
        self.changedFiles = changedFiles
        self.localOnlyFiles = localOnlyFiles
        self.hasUnreachableCommits = hasUnreachableCommits
        self.hasOperationInProgress = hasOperationInProgress
    }
}

public enum Git {
    static func run(_ arguments: [String], in directory: String, timeout: TimeInterval = 60) -> CommandResult? {
        Command.run(
            "/usr/bin/git",
            ["-C", directory, "--no-lazy-fetch",
             "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null",
             "-c", "core.untrackedCache=false", "-c", "maintenance.auto=false"] + arguments,
            environment: ["GIT_OPTIONAL_LOCKS": "0", "GIT_TERMINAL_PROMPT": "0"],
            timeout: timeout
        )
    }

    static func isGenerated(_ folder: BuildFolder, in checkout: Checkout) -> Bool {
        guard !FileFacts.exists(folder.path.appendingPath(".git")) else { return false }
        let parent = (folder.path as NSString).deletingLastPathComponent
        let hasSourceParent = parent == checkout.path || isIgnored(parent, in: checkout) == false
        return hasSourceParent && isIgnored(folder.path, in: checkout) == true
            && hasNoTrackedFiles(folder.path, in: checkout)
    }

    private static func isIgnored(_ path: String, in checkout: Checkout) -> Bool? {
        switch run(["check-ignore", "-q", "--", path], in: checkout.path)?.status {
        case 0: true
        case 1: false
        default: nil
        }
    }

    private static func hasNoTrackedFiles(_ path: String, in checkout: Checkout) -> Bool {
        guard let tracked = run(["--literal-pathspecs", "ls-files", "--cached", "--", path], in: checkout.path), tracked.succeeded
        else { return false }
        return tracked.output.isEmpty
    }

    private static func canInspect(_ checkout: Checkout) -> Bool {
        let unsafeConfig = #"^(filter\..*\.(process|clean|smudge)|core\.worktree|include.*\.path)$"#
        let perWorktree = checkout.gitDirectory.appendingPath("config.worktree")
        let scopes = FileFacts.exists(perWorktree) ? ["--local", "--worktree"] : ["--local"]
        return scopes.allSatisfy { scope in
            run(["config", scope, "--no-includes", "--name-only", "--get-regexp", unsafeConfig],
                in: checkout.path)?.status == 1
        }
    }

    static func changedFiles(in checkout: Checkout) -> [String]? {
        guard canInspect(checkout),
              let status = run(["status", "--porcelain=v1", "-z", "--no-renames", "--ignore-submodules=all"], in: checkout.path),
              status.succeeded else { return nil }
        return GitStatus.parse(status.output).changed
    }

    static func contents(of checkout: Checkout) -> WorktreeContents? {
        guard canInspect(checkout), !FileFacts.exists(checkout.path.appendingPath(".gitmodules")) else { return nil }
        let statusArguments = ["status", "--porcelain=v1", "-z", "--no-renames", "--untracked-files=all", "--ignored=matching"]
        let unreachableArguments = ["rev-list", "--max-count=1", "HEAD", "--not", "--branches", "--tags"]
        guard let status = run(statusArguments, in: checkout.path), status.succeeded,
              let unreachable = run(unreachableArguments, in: checkout.path), unreachable.succeeded
        else { return nil }
        let entries = GitStatus.parse(status.output)
        let generated = Set(BuildFolder.find(in: checkout).map(\.path))
        let localOnly = entries.ignored.filter { relative in
            guard BuildFolder.isRegenerable(relative) else { return true }
            if !relative.hasSuffix("/") { return false }
            return !generated.contains(checkout.path.appendingPath(String(relative.dropLast())))
        }
        let operations = ["rebase-merge", "rebase-apply", "MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "BISECT_LOG"]
        return WorktreeContents(
            changedFiles: entries.changed,
            localOnlyFiles: localOnly,
            hasUnreachableCommits: !unreachable.output.isEmpty,
            hasOperationInProgress: operations.contains {
                FileFacts.exists(checkout.gitDirectory.appendingPath($0))
            }
        )
    }

    static func removeWorktree(_ checkout: Checkout) -> Bool {
        run(["worktree", "remove", "--", checkout.path], in: checkout.mainCheckoutPath, timeout: 600)?.succeeded ?? false
    }
}

public struct GitStatus: Equatable, Sendable {
    public var changed: [String] = []
    public var ignored: [String] = []

    public static func parse(_ output: String) -> GitStatus {
        output.split(separator: "\0").reduce(into: GitStatus()) { status, entry in
            guard entry.count > 3 else { return }
            let path = String(entry.dropFirst(3))
            if entry.hasPrefix("!!") {
                status.ignored.append(path)
            } else {
                status.changed.append(path)
            }
        }
    }
}
