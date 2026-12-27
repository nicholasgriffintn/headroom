import Darwin
import Foundation

public struct RunningProcesses: Sendable {
    public let references: PathReferences
    private let commandLines: [String]

    public init(commandLines: [String], workingDirectories: [String]) {
        self.commandLines = commandLines.map(Self.normalised)
        references = PathReferences(commandLines + workingDirectories)
    }

    public static func current() -> RunningProcesses? {
        guard let listing = Command.run("/bin/ps", ["-axww", "-o", "command="], timeout: 15),
              listing.succeeded, !listing.output.isEmpty else { return nil }
        let identifiers = processIdentifiers()
        guard !identifiers.isEmpty else { return nil }
        return RunningProcesses(
            commandLines: listing.output.split(separator: "\n").map(String.init) + identifiers.compactMap(executable),
            workingDirectories: identifiers.compactMap(workingDirectory)
        )
    }

    public func isRunning(anyOf commands: [String]) -> Bool {
        commandLines.contains { line in
            commands.contains { line == $0 || line.hasPrefix($0 + " ") }
        }
    }

    private static func normalised(_ commandLine: String) -> String {
        if let bundle = commandLine.range(of: ".app/Contents/MacOS/") {
            return String(commandLine[bundle.upperBound...])
        }
        let parts = commandLine.split(separator: " ", maxSplits: 1)
        guard let first = parts.first else { return "" }
        let name = (String(first) as NSString).lastPathComponent
        return parts.count > 1 ? "\(name) \(parts[1])" : name
    }

    private static func processIdentifiers() -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var identifiers = [pid_t](repeating: 0, count: Int(count) + 64)
        let filled = proc_listallpids(&identifiers, Int32(identifiers.count * MemoryLayout<pid_t>.size))
        return Array(identifiers.prefix(Int(max(filled, 0)))).filter { $0 > 0 }
    }

    private static func workingDirectory(of identifier: pid_t) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(identifier, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafeBytes(of: info.pvi_cdir.vip_path) { string(from: $0) }
    }

    private static func executable(of identifier: pid_t) -> String? {
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(identifier, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return buffer.withUnsafeBytes { string(from: $0) }
    }

    private static func string(from bytes: UnsafeRawBufferPointer) -> String {
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
