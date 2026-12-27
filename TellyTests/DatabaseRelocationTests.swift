import Testing
import Foundation
@testable import Telly

/// Moving the store from its legacy location (tvOS: Application Support →
/// Caches): the database and its side files move, an existing destination is
/// never clobbered, and same-path / absent-legacy calls do nothing. Each test
/// works in its own fresh temp directory.
struct DatabaseRelocationTests {
    private let fm = FileManager.default

    private func scratch() throws -> URL {
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func write(_ text: String, _ url: URL) throws { try Data(text.utf8).write(to: url) }
    private func read(_ url: URL) -> String? { fm.contents(atPath: url.path).map { String(decoding: $0, as: UTF8.self) } }

    @Test func movesTheDatabaseAndItsSideFiles() throws {
        let dir = try scratch()
        let legacy = dir.appendingPathComponent("old.sqlite"), target = dir.appendingPathComponent("new.sqlite")
        try write("db", legacy)
        try write("wal", URL(fileURLWithPath: legacy.path + "-wal"))
        DatabaseRelocation.adopt(legacy, into: target, fileManager: fm)
        #expect(read(target) == "db")
        #expect(read(URL(fileURLWithPath: target.path + "-wal")) == "wal")
        #expect(!fm.fileExists(atPath: legacy.path))
    }

    @Test func neverClobbersAnExistingDestination() throws {
        let dir = try scratch()
        let legacy = dir.appendingPathComponent("old.sqlite"), target = dir.appendingPathComponent("new.sqlite")
        try write("old", legacy)
        try write("current", target)
        DatabaseRelocation.adopt(legacy, into: target, fileManager: fm)
        #expect(read(target) == "current")
        #expect(read(legacy) == "old")
    }

    @Test func samePathOrMissingLegacyIsANoOp() throws {
        let dir = try scratch()
        let target = dir.appendingPathComponent("new.sqlite")
        try write("current", target)
        DatabaseRelocation.adopt(target, into: target, fileManager: fm)
        DatabaseRelocation.adopt(dir.appendingPathComponent("absent.sqlite"), into: target, fileManager: fm)
        #expect(read(target) == "current")
    }
}
