import HeadroomCore
import SwiftUI

struct ReportSections: View {
    let report: ScanReport
    let model: StorageModel
    @State private var section = Section.ready
    @State private var selecting = false
    @State private var selected = Set<String>()
    @State private var confirming = false

    private enum Section { case ready, review, protected }

    private var items: [CleanupItem] {
        switch section {
        case .ready: report.automatic
        case .review: report.needingApproval
        case .protected: report.leftAlone
        }
    }

    private var batch: [CleanupItem] {
        selecting ? items.filter { $0.canBatch && selected.contains($0.id) } : report.automatic
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Storage", selection: $section) {
                Text("Ready (\(report.automatic.count))").tag(Section.ready)
                Text("Review (\(report.needingApproval.count))").tag(Section.review)
                Text("Protected (\(report.leftAlone.count))").tag(Section.protected)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .onChange(of: section) { reset() }
            if items.isEmpty {
                ContentUnavailableView(emptyTitle, systemImage: "checkmark.circle")
            } else if confirming {
                CleanupConfirmation(items: batch, space: model.space, cancel: { confirming = false }) {
                    if selecting { model.approveBatch(batch) } else { model.cleanEverythingSafe() }
                    reset()
                }
                .disabled(model.isBusy)
            } else {
                summary
                list
            }
        }
        .onAppear { chooseSection() }
        .onChange(of: report.date) { reset(); chooseSection() }
        .onChange(of: model.isBusy) { reset() }
    }

    private var list: some View {
        let visible = selecting ? items.filter(\.canBatch) : items
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(visible) { item in
                    HStack(spacing: 8) {
                        if selecting {
                            Toggle("Select \(item.title)", isOn: Binding(
                                get: { selected.contains(item.id) },
                                set: { enabled in
                                    if enabled { selected.insert(item.id) } else { selected.remove(item.id) }
                                }
                            ))
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                        }
                        CleanupRow(item: item, model: model, selecting: selecting)
                    }
                    if item.id != visible.last?.id { Divider() }
                }
            }
        }
        .id(section)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var emptyTitle: String {
        switch section {
        case .ready: "Nothing ready to clean"
        case .review: "Nothing needs approval"
        case .protected: "No protected items found"
        }
    }

    private var summary: some View {
        HStack {
            if section == .protected {
                Label("Protected worktrees can still have removable builds", systemImage: "lock")
                    .foregroundStyle(.secondary)
            } else if selecting {
                Text("\(selected.count) selected · \(batch.totalBytes.formattedBytes)").monospacedDigit()
                Spacer()
                Button("Cancel") { reset() }
                Button("Review…") { confirming = true }
                    .buttonStyle(.borderedProminent)
                    .disabled(selected.isEmpty)
            } else {
                Text(items.totalBytes.formattedBytes).font(.headline).monospacedDigit()
                Text(section == .ready ? "estimated" : "requires approval").foregroundStyle(.secondary)
                Spacer()
                if items.contains(where: \.canBatch) {
                    Button("Select…") { selecting = true }
                        .help("Select builds and caches. Worktrees and runtimes require separate approval.")
                }
                if section == .ready {
                    Button("Clean all…") { confirming = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .disabled(model.isBusy)
    }

    private func chooseSection() {
        if section == .ready && report.automatic.isEmpty && !report.needingApproval.isEmpty {
            section = .review
        }
    }

    private func reset() {
        confirming = false
        selecting = false
        selected.removeAll()
    }
}
