import Foundation

extension Int64 {
    var formattedBytes: String {
        formatted(.byteCount(style: .file, allowedUnits: [.mb, .gb, .tb]))
    }
}

extension Date {
    var relativeDescription: String {
        timeIntervalSinceNow > -60 ? "just now" : formatted(.relative(presentation: .named))
    }
}
