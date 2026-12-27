import HeadroomCore
import SwiftUI

struct CleanupConfirmation: View {
    let items: [CleanupItem]
    let space: DiskSpace?
    let cancel: () -> Void
    let confirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Permanently delete \(items.totalBytes.formattedBytes)?").font(.headline)
            if let space {
                Text("Estimated free space afterwards: \(min(space.capacity, space.free + items.totalBytes).formattedBytes)")
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(items) { item in
                        HStack {
                            Text(item.title).fontWeight(.medium)
                            Spacer()
                            Text(item.bytes.formattedBytes).monospacedDigit()
                        }
                        Text((item.id as NSString).abbreviatingWithTildeInPath)
                            .foregroundStyle(.secondary).font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                        Divider()
                    }
                }
            }
            HStack {
                Text("Checks run again before deletion.").font(.callout)
                Spacer()
                Button("Cancel", action: cancel)
                Button("Delete permanently", role: .destructive, action: confirm)
                    .disabled(items.isEmpty)
            }
        }
    }
}
