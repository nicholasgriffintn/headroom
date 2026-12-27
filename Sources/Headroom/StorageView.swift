import HeadroomCore
import SwiftUI

struct StorageView: View {
    let model: StorageModel
    let explore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                SpaceHeader(space: model.space)
                Button("Explore", systemImage: "chart.bar.xaxis", action: explore)
            }
            AutomaticCleaning(model: model)
            if let problem = model.problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let report = model.report {
                ReportSections(report: report, model: model)
            } else if model.isBusy {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Checking worktrees, builds and caches…").font(.headline)
                    Text("Large projects can take a minute.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("Scan unavailable", systemImage: "externaldrive.badge.exclamationmark",
                    description: Text("Headroom couldn’t check the disk or running apps. Try scanning again."))
            }
            Divider()
            StorageFooter(model: model)
        }
        .padding(18)
        .frame(width: 510, height: 594)
    }
}

private struct SpaceHeader: View {
    let space: DiskSpace?

    var body: some View {
        if let space {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(space.free.formattedBytes) free")
                        .font(.title.weight(.semibold))
                    Spacer()
                    Text("of \(space.capacity.formattedBytes)")
                        .foregroundStyle(.secondary)
                }
                .monospacedDigit()
                ProgressView(value: space.usedFraction)
                    .tint(space.isLow ? .orange : .accentColor)
                    .accessibilityLabel("Disk used")
            }
        }
    }
}

private struct AutomaticCleaning: View {
    let model: StorageModel
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Toggle("Automatic cleaning", isOn: Binding(
                get: { model.isAutomatic },
                set: { enabled in
                    if enabled { confirming = true } else { model.setAutomatic(false) }
                }
            ))
            .fontWeight(.medium)
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(!model.isAutomatic && (model.isBusy || model.report == nil))
            Text("Remove builds idle for 7 days. Below 10% free, remove builds idle for 2 days and clear unused caches. Worktrees always need approval.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if confirming {
                Text("Permanently delete ready items now and automatically at login and on later scans?")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Cancel") { confirming = false }
                    Button("Enable and clean", role: .destructive) {
                        confirming = false
                        model.setAutomatic(true)
                    }.disabled(model.isBusy)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
        .onChange(of: model.isBusy) { confirming = false }
    }
}
