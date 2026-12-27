import HeadroomCore
import SwiftUI

@MainActor
final class ExplorerWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let model = ExplorerModel()

    func open() {
        if window == nil {
            let controller = NSHostingController(rootView: StorageExplorer(model: model))
            let window = NSWindow(contentViewController: controller)
            window.title = "Headroom · Explore storage"
            window.setContentSize(NSSize(width: 840, height: 560))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        if window?.isVisible != true { model.refresh() }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { model.stop() }
}

private struct StorageExplorer: View {
    @Bindable var model: ExplorerModel

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                List {
                    Section("Locations") {
                        ForEach(StorageLocation.locations) { location in
                            Button { model.select(location) } label: {
                                Label(location.title, systemImage: location.symbol)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 6).padding(.horizontal, 8)
                                    .background(model.root == location ? Color.accentColor.opacity(0.18) : .clear,
                                                in: RoundedRectangle(cornerRadius: 7))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listStyle(.sidebar)
                Button("Choose folder…", systemImage: "folder.badge.plus") { model.chooseFolder() }
                    .padding(.horizontal, 16).padding(.bottom, 16)
            }
            .frame(width: 190)
            .background(.bar)
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                controls
                if let report = model.report {
                    ExplorerResults(model: model, report: report)
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Measuring \(model.folder.lastPathComponent)…")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Divider()
                Text("Sizes show allocated space. Shared blocks can make the space you recover smaller. Use Finder to manage files.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 750, minHeight: 480)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Back", systemImage: "chevron.left") { model.back() }
                    .labelStyle(.iconOnly).disabled(!model.canGoBack)
                Text((model.folder.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1).truncationMode(.middle).font(.headline)
                Spacer()
                RevealButton(path: model.folder.path, title: model.folder.lastPathComponent)
                Button("Refresh", systemImage: "arrow.clockwise") { model.refresh() }
                    .labelStyle(.iconOnly).disabled(model.report == nil)
            }
            HStack {
                Picker("Show", selection: $model.largeOnly) {
                    Text("Breakdown").tag(false)
                    Text("Files ≥ 100 MB").tag(true)
                }
                .labelsHidden().pickerStyle(.segmented).fixedSize()
                Spacer()
                TextField("Filter by name", text: $model.search)
                    .textFieldStyle(.roundedBorder).frame(maxWidth: 200)
            }
            if model.largeOnly {
                Toggle("Last modified over 90 days ago", isOn: $model.olderOnly)
            }
        }
    }
}
