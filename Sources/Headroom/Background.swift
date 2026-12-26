enum Background {
    static func run<Output: Sendable>(_ work: @escaping @Sendable () -> Output) async -> Output {
        await Task.detached(priority: .utility, operation: work).value
    }
}
