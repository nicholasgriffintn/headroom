import SwiftUI

@MainActor
enum FinderSelection {
    static func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}

struct RevealButton: View {
    let path: String
    let title: String

    var body: some View {
        Button { FinderSelection.reveal(path) } label: {
            Image(systemName: "magnifyingglass")
        }
        .buttonStyle(.borderless)
        .help("Reveal in Finder")
        .accessibilityLabel("Reveal \(title) in Finder")
    }
}
