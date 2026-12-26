import Testing
@testable import HeadroomCore

struct PathReferencesTests {
    @Test func matchesThePathAndAnythingInsideIt() {
        #expect(PathReferences(["/w/app"]).mention("/w/app"))
        #expect(PathReferences(["node /w/app/server.js"]).mention("/w/app"))
        #expect(PathReferences(["tool --root=\"/w/app\""]).mention("/w/app"))
    }

    @Test func ignoresSiblingsThatShareAPrefix() {
        #expect(!PathReferences(["/w/app-inbox/run"]).mention("/w/app"))
    }

    @Test func attributesNestedWorktreesToThemselves() {
        let nested = "/w/app/.claude/worktrees/one"
        let references = PathReferences(["vite \(nested)/index.ts"])
        #expect(references.mention(nested))
        #expect(!references.mention("/w/app", ignoring: [nested]))
        #expect(references.mention("/w/app", ignoring: ["/w/app/.claude/worktrees/on"]))
    }
}
