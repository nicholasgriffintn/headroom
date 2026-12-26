import Foundation
import Testing
@testable import HeadroomCore

struct SimulatorRuntimeTests {
    @Test func comparesVersionsNumericallyWithinAPlatform() throws {
        let runtimes = try SimulatorRuntime.parse(Data("""
        {
          "a": {"identifier": "a", "version": "9.3", "platformIdentifier": "com.apple.platform.iphonesimulator",
                "sizeBytes": 1, "deletable": true},
          "b": {"identifier": "b", "version": "18.3.1", "platformIdentifier": "com.apple.platform.iphonesimulator",
                "sizeBytes": 1, "deletable": true, "lastUsedAt": "2026-11-10T20:35:22Z"},
          "c": {"identifier": "c", "version": "26.5", "platformIdentifier": "com.apple.platform.watchsimulator",
                "sizeBytes": 1, "deletable": true}
        }
        """.utf8))
        let byIdentifier = Dictionary(uniqueKeysWithValues: runtimes.map { ($0.identifier, $0) })
        let old = try #require(byIdentifier["a"])
        let new = try #require(byIdentifier["b"])
        let watch = try #require(byIdentifier["c"])
        #expect(old.isOlder(than: new))
        #expect(!new.isOlder(than: old))
        #expect(!new.isOlder(than: watch))
        #expect(new.title == "iOS 18.3.1 simulator")
    }
}
