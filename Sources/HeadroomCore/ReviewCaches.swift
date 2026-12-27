import Foundation

enum ReviewCaches {
    static func rules(home: String) -> [CacheRule] {
        let library = home.appendingPath("Library")
        let caches = library.appendingPath("Caches")
        let webCaches = [
            ("Chrome", "Google/Chrome/Default", "Google Chrome"),
            ("Helium", "net.imput.helium/Default", "Helium"),
            ("Codex", "Codex/Default", "Codex"),
            ("Codex browser", "Codex/Default/Partitions/codex-browser-app", "Codex"),
        ].flatMap { title, profile, app in
            ["Cache", "Code Cache"].map { folder in
                CacheRule("\(title) \(folder.lowercased())", caches.appendingPath(profile).appendingPath(folder),
                          blockedBy: [app], review: "Pages may load more slowly next time")
            }
        }
        let claude = library.appendingPath("Application Support/Claude")
        let downloads = CacheRule("Claude web cache", claude.appendingPath("Cache.noindex"),
                                  blockedBy: ["Claude"], review: "Pages may load more slowly next time")
        return webCaches + [downloads] + simulatorBuilds(claude.appendingPath("simulator-builds"))
            + playwrightBrowsers(caches.appendingPath("ms-playwright"))
    }

    private static func simulatorBuilds(_ root: String) -> [CacheRule] {
        FileFacts.children(root).flatMap { name -> [CacheRule] in
            guard name.count == 16, name.allSatisfy(\.isHexDigit) else { return [] }
            let data = root.appendingPath(name).appendingPath("DerivedData")
            return [("Build", "build output"), ("ModuleCache.noindex", "module cache"),
                    ("SourcePackages/artifacts", "package downloads")].map { folder, title in
                CacheRule("Claude simulator \(title)", data.appendingPath(folder),
                          blockedBy: ["Claude", "Xcode", "xcodebuild", "swift", "swift-build", "Simulator"],
                          minimumAge: 7 * .day, review: "Next simulator build may need to rebuild or download packages")
            }
        }
    }

    private static func playwrightBrowsers(_ root: String) -> [CacheRule] {
        let installed = FileFacts.children(root).filter { name in
            FileFacts.isRealDirectory(root.appendingPath(name))
                && FileFacts.exists(root.appendingPath(name).appendingPath("INSTALLATION_COMPLETE"))
        }
        return olderBrowsers(installed).map { name in
            CacheRule("Playwright · \(name)", root.appendingPath(name),
                      blockedBy: ["playwright", "playwright-cli", "chrome-headless-shell", "Chromium"],
                      minimumAge: 7 * .day, review: "Older projects may need to reinstall this browser")
        }
    }

    static func olderBrowsers(_ names: [String]) -> [String] {
        ["chromium-", "chromium_headless_shell-", "webkit-", "firefox-"].flatMap { prefix -> [String] in
            let revisions = names.compactMap { name -> Int? in
                guard name.hasPrefix(prefix), let revision = Int(name.dropFirst(prefix.count)),
                      revision > 0, name == prefix + String(revision) else { return nil }
                return revision
            }
            guard let newest = revisions.max() else { return [] }
            return revisions.filter { $0 < newest }.map { prefix + String($0) }
        }
    }
}
