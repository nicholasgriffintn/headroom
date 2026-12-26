import HeadroomCore
import SwiftUI

struct CleanupRow: View {
    let item: CleanupItem
    let model: StorageModel
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    Text([item.subtitle, item.verdict.reason].compactMap { $0 }.joined(separator: " · "))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if !item.isUnmeasured {
                    Text(item.bytes.formattedBytes).monospacedDigit().fixedSize()
                }
                if item.id.hasPrefix("/") {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.id)])
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .buttonStyle(.borderless)
                    .help("Reveal in Finder")
                    .accessibilityLabel("Reveal \(item.title) in Finder")
                }
                if Cleaner.isAllowed(item.verdict, authority: .approvedByUser) {
                    Button("Delete…") { confirming.toggle() }
                        .controlSize(.small)
                        .disabled(model.isBusy || confirming)
                        .accessibilityLabel("Delete \(item.title)")
                }
            }
            if confirming {
                Text(warning).font(.callout).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Cancel") { confirming = false }
                    Button("Delete permanently", role: .destructive) {
                        confirming = false
                        model.approve(item)
                    }
                    .disabled(model.isBusy)
                }
            }
        }
        .padding(.vertical, 9)
        .padding(.trailing, 8)
        .help(item.id)
        .onChange(of: model.isBusy) { confirming = false }
    }

    private var symbol: String {
        switch item.target {
        case .protectedCheckout: "lock"
        case .buildFolder: "hammer"
        case .cache: "shippingbox"
        case .worktree: "arrow.triangle.branch"
        case .simulatorRuntime: "iphone"
        }
    }

    private var warning: String {
        switch item.target {
        case .worktree: "Remove this entire worktree, including ignored build files? This can’t be undone.\n\(item.id)"
        case .simulatorRuntime: "Remove this runtime from Xcode? You’ll need to download it again to use it."
        default: "This folder will be deleted permanently.\n\(item.id)"
        }
    }
}
