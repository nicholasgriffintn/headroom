import HeadroomCore
import SwiftUI

struct ReportSections: View {
    let report: ScanReport
    let model: StorageModel
    @State private var section = Section.ready
    @State private var confirmingAll = false

    private enum Section { case ready, review, protected }

    private var items: [CleanupItem] {
        switch section {
        case .ready: report.automatic
        case .review: report.needingApproval
        case .protected: report.leftAlone
        }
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
            .onChange(of: section) { confirmingAll = false }
            if items.isEmpty {
                ContentUnavailableView(emptyTitle, systemImage: "checkmark.circle")
            } else {
                summary
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { item in
                            CleanupRow(item: item, model: model)
                            if item.id != items.last?.id { Divider() }
                        }
                    }
                }
                .id(section)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onChange(of: report.date) { confirmingAll = false }
        .onChange(of: model.isBusy) { confirmingAll = false }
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
            } else if confirmingAll {
                Text("Permanently delete \(items.totalBytes.formattedBytes)?").fontWeight(.medium)
                Spacer()
                Button("Cancel") { confirmingAll = false }
                Button("Delete all", role: .destructive) {
                    confirmingAll = false
                    model.cleanEverythingSafe()
                }
            } else {
                Text(items.totalBytes.formattedBytes).font(.headline).monospacedDigit()
                Text(section == .ready ? "estimated" : "requires approval").foregroundStyle(.secondary)
                Spacer()
                if section == .ready {
                    Button("Clean all…") { confirmingAll = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        .disabled(model.isBusy)
    }
}
