import SwiftUI

struct StorageFooter: View {
    let model: StorageModel

    var body: some View {
        HStack {
            if model.isBusy { ProgressView().controlSize(.small) }
            TimelineView(.periodic(from: .now, by: 60)) { _ in Text(status) }
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            if case .cleaning = model.activity {
                Button("Stop after this item") { model.stop() }
            } else {
                Button("Scan again", systemImage: "arrow.clockwise") { model.refresh() }
                    .disabled(model.isBusy)
                    .buttonStyle(.borderless)
            }
            Menu("Options", systemImage: "ellipsis.circle") {
                Menu("Recently cleaned") {
                    ForEach(model.history.records.prefix(10)) { record in
                        Text("\(record.bytes.formattedBytes)  \(record.title), \(record.date.relativeDescription)")
                    }
                }
                .disabled(model.history.records.isEmpty)
                Divider()
                Button("Quit Headroom") { NSApp.terminate(nil) }
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private var status: String {
        switch model.activity {
        case .scanning: return "Scanning…"
        case .cleaning(let title): return "Cleaning \(title)"
        case .idle:
            let cleaned = model.history.bytesThisWeek
            if cleaned > 0 { return "Cleaned about \(cleaned.formattedBytes) this week" }
            return model.report.map { "Scanned \($0.date.relativeDescription)" } ?? "Couldn't scan this Mac"
        }
    }
}
