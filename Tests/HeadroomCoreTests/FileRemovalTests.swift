import Foundation
import Testing
@testable import HeadroomCore

final class FileRemovalTests {
    let home = NSTemporaryDirectory().appendingPath(UUID().uuidString)
    let files = FileManager.default

    init() throws {
        try files.createDirectory(atPath: home, withIntermediateDirectories: true)
    }

    deinit {
        try? files.removeItem(atPath: home)
    }

    private func makeFolder(_ name: String) throws -> String {
        let path = home.appendingPath(name)
        try files.createDirectory(atPath: path, withIntermediateDirectories: true)
        try Data(repeating: 7, count: 65_536).write(to: URL(fileURLWithPath: path.appendingPath("file")))
        return path
    }

    @Test func removesTheFolderAndLeavesNothingHeld() throws {
        let folder = try makeFolder("target")
        let holding = HoldingFolder(home: home)
        #expect(holding.remove(folder))
        #expect(!files.fileExists(atPath: folder))
        #expect(FileFacts.children(holding.path).isEmpty)
    }

    @Test func refusesSymbolicLinks() throws {
        let folder = try makeFolder("real")
        let link = home.appendingPath("target")
        try files.createSymbolicLink(atPath: link, withDestinationPath: folder)
        #expect(!HoldingFolder(home: home).remove(link))
        #expect(files.fileExists(atPath: folder.appendingPath("file")))
    }

    @Test func refusesRedirectedParents() throws {
        let folder = try makeFolder("real/target")
        let link = home.appendingPath("link")
        try files.createSymbolicLink(atPath: link, withDestinationPath: home.appendingPath("real"))
        let holding = HoldingFolder(home: home)
        #expect(!holding.remove(link.appendingPath("target")))
        #expect(!holding.remove(home.appendingPath("real/../real/target")))
        #expect(files.fileExists(atPath: folder))
    }

    @Test func refusesAReplacementAfterScanning() throws {
        let folder = try makeFolder("target")
        let identity = try #require(FileFacts.directoryIdentity(folder))
        try files.moveItem(atPath: folder, toPath: home.appendingPath("previous"))
        let replacement = try makeFolder("target")
        #expect(!HoldingFolder(home: home).remove(folder, expected: identity))
        #expect(files.fileExists(atPath: replacement))
    }

    @Test func recoveryOnlyRemovesItsOwnEntries() throws {
        let holding = HoldingFolder(home: home)
        let relative = "Library/Application Support/Headroom/Removing"
        let interrupted = try makeFolder("\(relative)/\(UUID().uuidString)")
        let unrelated = try makeFolder("\(relative)/unrelated")
        holding.finishInterruptedRemovals()
        #expect(!files.fileExists(atPath: interrupted))
        #expect(files.fileExists(atPath: unrelated))
    }

    @Test func countsOnlySpaceThatDeletionWouldFree() throws {
        let folder = try makeFolder("target")
        #expect(DiskMeasure.reclaimableBytes(at: folder) >= 65_536)

        let file = folder.appendingPath("file")
        try files.linkItem(atPath: file, toPath: folder.appendingPath("inside"))
        #expect(DiskMeasure.reclaimableBytes(at: folder) >= 65_536)
        try files.linkItem(atPath: file, toPath: home.appendingPath("outside"))
        #expect(DiskMeasure.reclaimableBytes(at: folder) == 0)
    }

    @Test func explorerGroupsNestedFilesWithoutFollowingLinksOrCountingHardLinksTwice() throws {
        let nested = try makeFolder("root/build/debug")
        let outside = try makeFolder("outside")
        let root = home.appendingPath("root")
        try files.createSymbolicLink(atPath: root.appendingPath("alias"), withDestinationPath: outside)
        try files.linkItem(atPath: nested.appendingPath("file"), toPath: nested.appendingPath("other"))
        let report = StorageBreakdown(path: root)
        #expect(report.complete)
        #expect(report.entries.map(\.name) == ["build"])
        #expect(report.allocated == 65_536)
        #expect(report.largeFiles.isEmpty)
        #expect(!StorageBreakdown(path: root.appendingPath("missing")).complete)
    }

    @Test func sharedClonesAreNotCounted() throws {
        let folder = try makeFolder("node_modules")
        #expect(clonefile(folder.appendingPath("file"), home.appendingPath("clone"), 0) == 0)
        #expect(DiskMeasure.reclaimableBytes(at: folder) == 0)
    }
}
