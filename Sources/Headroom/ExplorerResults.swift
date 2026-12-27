import HeadroomCore
import SwiftUI

struct ExplorerResults: View {
    let model: ExplorerModel
    let report: StorageBreakdown

    var body: some View {
        let entries = model.entries
        let largest = entries.first?.bytes ?? 1
        HStack(alignment: .firstTextBaseline) {
            Text(report.allocated.formattedBytes).font(.title2.bold()).monospacedDigit()
            Text("in folder").foregroundStyle(.secondary)
            Spacer()
            Text("\(entries.count) shown").foregroundStyle(.secondary)
        }
        if !report.complete {
            Label("Some locations were inaccessible. Sizes may be incomplete.", systemImage: "lock")
                .font(.callout).foregroundStyle(.secondary)
        }
        if entries.isEmpty {
            ContentUnavailableView("No matching items", systemImage: "folder")
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(entries) { entry in
                        row(entry, largest: largest)
                        Divider()
                    }
                }
                .padding(.trailing, 10)
            }
            .id(model.folder)
        }
    }

    private func row(_ entry: StorageEntry, largest: Int64) -> some View {
        HStack(spacing: 12) {
            Button {
                if entry.isDirectory { model.enter(entry) }
                else { FinderSelection.reveal(entry.id) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: entry.isDirectory ? "folder.fill" : "doc")
                        .foregroundStyle(entry.isDirectory ? Color.accentColor : .secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.name).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(entry.bytes.formattedBytes).monospacedDigit().fixedSize()
                        }
                        if model.largeOnly {
                            Text("Modified \(entry.modified.formatted(date: .abbreviated, time: .omitted)) · \((entry.id as NSString).abbreviatingWithTildeInPath)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                        ProgressView(value: Double(entry.bytes), total: Double(largest))
                            .tint(entry.isDirectory ? Color.accentColor : .teal)
                            .accessibilityHidden(true)
                    }
                    Image(systemName: "chevron.right").opacity(entry.isDirectory ? 0.55 : 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(entry.id)
            RevealButton(path: entry.id, title: entry.name)
        }
        .padding(.vertical, 10)
    }
}
