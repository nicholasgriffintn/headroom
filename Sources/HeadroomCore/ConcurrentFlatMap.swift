import Foundation

extension Array where Element: Sendable {
    func concurrentFlatMap<Output: Sendable>(
        width: Int = 4,
        _ transform: @escaping @Sendable (Element) -> [Output]
    ) -> [Output] {
        let results = LockedResults<Output>()
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = width
        queue.qualityOfService = .utility
        for element in self {
            queue.addOperation { results.append(transform(element)) }
        }
        queue.waitUntilAllOperationsAreFinished()
        return results.values
    }
}

private final class LockedResults<Output: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Output] = []

    var values: [Output] { lock.withLock { storage } }

    func append(_ output: [Output]) {
        lock.withLock { storage.append(contentsOf: output) }
    }
}
