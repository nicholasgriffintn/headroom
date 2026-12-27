import Foundation
import HeadroomCore
import Observation
import ServiceManagement

@MainActor
@Observable
final class StorageModel {
    enum Activity: Equatable {
        case idle
        case scanning
        case cleaning(String)
    }

    private static let automaticKey = "automaticCleaning"
    private static let checkInterval: Duration = .seconds(600)
    private static let scanInterval: TimeInterval = 86_400
    private static let lowSpaceScanInterval: TimeInterval = 3 * 3_600

    private(set) var space = DiskSpace.current()
    private(set) var report: ScanReport?
    private(set) var activity = Activity.scanning
    private(set) var history = CleaningHistory()
    private(set) var problem: String?
    private(set) var isAutomatic = UserDefaults.standard.bool(forKey: automaticKey)
    private var lastAttempt: Date?
    private var isStopRequested = false

    var isBusy: Bool { activity != .idle }

    func start(review: Bool) {
        Task {
            if !review { await Background.run { HoldingFolder().finishInterruptedRemovals() } }
            activity = .idle
            if review { await scan() }
            while !Task.isCancelled {
                await check()
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    func setAutomatic(_ enabled: Bool) {
        guard !enabled || !isBusy else { return }
        problem = nil
        let service = SMAppService.mainApp
        do {
            if enabled && service.status != .enabled {
                try service.register()
            } else if !enabled && service.status != .notRegistered {
                try service.unregister()
            }
        } catch {
            problem = "Couldn’t update the login item. \(error.localizedDescription)"
            if enabled { return }
        }
        isAutomatic = enabled
        UserDefaults.standard.set(enabled, forKey: Self.automaticKey)
        if enabled {
            cleanEverythingSafe()
        } else {
            isStopRequested = true
        }
    }

    func refresh() {
        Task {
            guard !isBusy else { return }
            problem = nil
            await scan()
        }
    }

    func cleanEverythingSafe() {
        guard !isBusy, let items = report?.automatic, !items.isEmpty else { return }
        Task { await clean(items, authority: .automatic) }
    }

    func approveBatch(_ items: [CleanupItem]) {
        guard !items.isEmpty, items.allSatisfy(\.canBatch) else { return }
        Task { await clean(items, authority: .approvedByUser) }
    }

    func approve(_ item: CleanupItem) {
        Task { await clean([item], authority: .approvedByUser) }
    }

    func stop() {
        isStopRequested = true
    }

    private func check() async {
        space = DiskSpace.current()
        guard !isBusy else { return }
        let interval = space?.isLow == true ? Self.lowSpaceScanInterval : Self.scanInterval
        let becameLow = space?.isLow == true && report?.isLowOnSpace == false
        if let lastAttempt, !becameLow, Date.now.timeIntervalSince(lastAttempt) < interval { return }
        await scan()
        if isAutomatic, let items = report?.automatic, !items.isEmpty {
            await clean(items, authority: .automatic)
        }
    }

    private func scan() async {
        activity = .scanning
        lastAttempt = .now
        report = await Background.run { Scanner().scan() }
        space = DiskSpace.current()
        activity = .idle
    }

    private func clean(_ items: [CleanupItem], authority: Cleaner.Authority) async {
        guard !isBusy else { return }
        problem = nil
        isStopRequested = false
        var skipped = 0
        for item in items {
            if isStopRequested { break }
            activity = .cleaning(item.title)
            let succeeded = await Background.run { Cleaner().clean(item, authority: authority) }
            if succeeded {
                history.add(title: "\(item.title), \(item.subtitle)", bytes: item.bytes)
            } else {
                skipped += 1
            }
            space = DiskSpace.current()
        }
        if skipped > 0 {
            problem = "Couldn’t clean \(skipped) \(skipped == 1 ? "item" : "items"). Some files may have changed or be in use."
        }
        await scan()
    }
}
