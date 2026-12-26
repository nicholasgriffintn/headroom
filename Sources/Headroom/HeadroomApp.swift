import SwiftUI

struct HeadroomApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            StorageView(model: delegate.model)
        } label: {
            MenuBarLabel(model: delegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarLabel: View {
    let model: StorageModel

    var body: some View {
        Image(systemName: model.space?.isLow == true ? "externaldrive.badge.exclamationmark" : "internaldrive")
        Text(model.space?.free.formatted(.byteCount(style: .file, allowedUnits: .gb)) ?? "")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = StorageModel()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
        if !model.isAutomatic { showWindow() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    private func showWindow() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: StorageView(model: model)))
        window.title = "Headroom"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
