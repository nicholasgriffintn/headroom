import Foundation

public struct BuildFolder: Hashable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case cargo = "Rust build"
        case nodeModules = "Node packages"
        case swift = "Swift build"
        case next = "Next.js build"
        case nuxt = "Nuxt build"
        case svelteKit = "SvelteKit build"
        case turbo = "Turborepo cache"
        case cdk = "AWS CDK output"

        var folderName: String {
            switch self {
            case .cargo: "target"
            case .nodeModules: "node_modules"
            case .swift: ".build"
            case .next: ".next"
            case .nuxt: ".nuxt"
            case .svelteKit: ".svelte-kit"
            case .turbo: ".turbo"
            case .cdk: "cdk.out"
            }
        }

        var isResolvedFromNestedWorktrees: Bool { self == .nodeModules }

        func isConfirmed(at path: String) -> Bool {
            let parent = (path as NSString).deletingLastPathComponent
            return switch self {
            case .cargo:
                FileFacts.text(path.appendingPath("CACHEDIR.TAG"))?.contains("created by cargo") ?? false
            case .cdk:
                FileFacts.exists(path.appendingPath("cdk.out"))
            case .swift:
                FileFacts.exists(parent.appendingPath("Package.swift"))
            case .nodeModules:
                FileFacts.exists(parent.appendingPath("package.json")) && !BuildFolder.sharesFilesWithStore(path)
            case .next, .nuxt, .svelteKit, .turbo:
                FileFacts.exists(parent.appendingPath("package.json"))
            }
        }
    }

    public let path: String
    public let kind: Kind

    private static let searchDepth = 6
    static let folderNames = Set(Kind.allCases.map(\.folderName))
    static func isRegenerable(_ relativePath: String) -> Bool {
        if relativePath.hasSuffix("/") {
            return folderNames.contains((relativePath as NSString).lastPathComponent)
        }
        return relativePath.hasSuffix(".tsbuildinfo") || (relativePath as NSString).lastPathComponent == ".DS_Store"
    }

    static func find(in checkout: Checkout) -> [BuildFolder] {
        search(checkout.path, depth: searchDepth)
    }

    private static func sharesFilesWithStore(_ path: String) -> Bool {
        FileFacts.exists(path.appendingPath(".modules.yaml"))
    }

    private static func search(_ directory: String, depth: Int) -> [BuildFolder] {
        FileFacts.children(directory).flatMap { name -> [BuildFolder] in
            let path = directory.appendingPath(name)
            guard name != ".git", FileFacts.isRealDirectory(path), !FileFacts.exists(path.appendingPath(".git")) else { return [] }
            if let kind = Kind.allCases.first(where: { $0.folderName == name }) {
                return kind.isConfirmed(at: path) ? [BuildFolder(path: path, kind: kind)] : []
            }
            guard depth > 1 else { return [] }
            return search(path, depth: depth - 1)
        }
    }
}
