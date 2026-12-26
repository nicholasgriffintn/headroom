import Foundation
import HeadroomCore

enum ScanCommand {
    static func run() {
        guard let report = Scanner().scan() else {
            print("Couldn't scan this Mac.")
            exit(1)
        }
        print("Read-only scan. No files were deleted.")
        printSection("Eligible for automatic cleaning", report.automatic)
        printSection("Needs your approval", report.needingApproval)
        printSection("Left alone", report.leftAlone)
    }

    private static func printSection(_ title: String, _ items: [CleanupItem]) {
        let summary = items.contains(where: \.isUnmeasured) ? "\(items.count) items" : items.totalBytes.formattedBytes
        print("\n\(title): \(summary)")
        for item in items {
            let reason = item.verdict.reason.map { " (\($0))" } ?? ""
            let size = item.isUnmeasured ? "Skipped" : item.bytes.formattedBytes
            print("  \(size)  \(item.title), \(item.subtitle)\(reason)")
        }
    }
}
