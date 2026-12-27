import AppKit
import HeadroomCore
import Observation

struct StorageLocation: Identifiable, Hashable {
    let url: URL
    let title: String
    let symbol: String
    var id: URL { url }

    init(_ title: String, _ symbol: String, _ path: String) {
        self.title = title
        self.symbol = symbol
        url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
    }

    static let caches = StorageLocation("App caches", "shippingbox", "~/Library/Caches")
    static let locations = [
        caches,
        StorageLocation("App data", "folder.badge.gearshape", "~/Library/Application Support"),
        StorageLocation("Applications", "square.grid.2x2", "/Applications"),
        StorageLocation("Downloads", "arrow.down.circle", "~/Downloads"),
        StorageLocation("Workspace", "chevron.left.forwardslash.chevron.right", "~/workspace"),
        StorageLocation("Xcode", "hammer", "~/Library/Developer"),
        StorageLocation("Claude builds", "iphone", "~/Library/Application Support/Claude/simulator-builds"),
        StorageLocation("pnpm store", "shippingbox", "~/Library/pnpm/store"),
        StorageLocation("Rust toolchains", "wrench.and.screwdriver", "~/.rustup/toolchains"),
        StorageLocation("Node versions", "cube", "~/.local/share/fnm/node-versions"),
        StorageLocation("User caches", "externaldrive", "~/.cache"),
    ].filter { FileFacts.isRealDirectory($0.url.path) }
}

@MainActor
@Observable
final class ExplorerModel {
    var root = StorageLocation.caches
    var report: StorageBreakdown?
    var largeOnly = false
    var olderOnly = false
    var search = ""
    private(set) var folder = StorageLocation.caches.url
    private var previous: [(URL, StorageBreakdown)] = []
    private var scan: Task<StorageBreakdown, Never>?

    var canGoBack: Bool { !previous.isEmpty }
    var entries: [StorageEntry] {
        guard let report else { return [] }
        let cutoff = Date.now.addingTimeInterval(-90 * 86_400)
        return (largeOnly ? report.largeFiles : report.entries).filter {
            (!largeOnly || !olderOnly || $0.modified < cutoff)
                && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
        }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Explore"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        select(StorageLocation(url.lastPathComponent, "folder", url.path))
    }

    func select(_ location: StorageLocation) {
        root = location
        previous.removeAll()
        show(location.url)
    }

    func enter(_ entry: StorageEntry) {
        guard let report, entry.isDirectory else { return }
        previous.append((folder, report))
        show(URL(fileURLWithPath: entry.id, isDirectory: true))
    }

    func back() {
        guard let (url, saved) = previous.popLast() else { return }
        show(url, saved: saved)
    }

    func stop() {
        scan?.cancel()
    }

    func refresh() {
        stop()
        report = nil
        let path = folder.path
        let job = Task.detached(priority: .utility) { StorageBreakdown(path: path) }
        scan = job
        Task {
            let result = await job.value
            guard !job.isCancelled else { return }
            report = result
            scan = nil
        }
    }

    private func show(_ url: URL, saved: StorageBreakdown? = nil) {
        stop()
        folder = url
        largeOnly = false
        olderOnly = false
        search = ""
        report = saved
        if saved == nil { refresh() }
    }
}
