import Testing
@testable import HeadroomCore

struct WorktreeStatusTests {
    @Test func separatesChangedFromIgnoredFiles() {
        let status = GitStatus.parse(" M src/a b.ts\0?? new.ts\0!! .env\0!! node_modules/\0")
        #expect(status == GitStatus(changed: ["src/a b.ts", "new.ts"], ignored: [".env", "node_modules/"]))
    }

    @Test(arguments: [".env", ".dev.vars", "apps/api/.wrangler/", "data/local.sqlite", "targets/", "build/", "target/.env", "dist/local.sqlite", ".cache/private/"])
    func localDataIsNotRegenerable(path: String) {
        #expect(!BuildFolder.isRegenerable(path))
    }

    @Test(arguments: ["node_modules/", "apps/web/.next/", "crates/x/target/", "tsconfig.tsbuildinfo"])
    func buildOutputIsRegenerable(path: String) {
        #expect(BuildFolder.isRegenerable(path))
    }
}
