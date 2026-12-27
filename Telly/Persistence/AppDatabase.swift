import Foundation
import GRDB

/// Owns the app's SQLite connection and schema migrations. Tests open an
/// in-memory queue which — per the GRDB choice — IS the test backend, so there
/// is no hand-written fake store; the app opens the file-backed `makeShared`.
struct AppDatabase {
    let queue: DatabaseQueue

    init(_ queue: DatabaseQueue) throws {
        self.queue = queue
        try Self.migrator.migrate(queue)
    }

    /// A fresh in-memory database carrying the current schema.
    static func makeInMemory() throws -> AppDatabase {
        try AppDatabase(DatabaseQueue())
    }

    /// The on-device database file at ``sharedUrl()`` (created lazily).
    static func makeShared() throws -> AppDatabase {
        try AppDatabase(DatabaseQueue(path: try sharedUrl().path))
    }

    /// Where the on-device database lives; shared with the DEBUG state reset so
    /// it wipes exactly the file the app opens. A database left at the legacy
    /// location by an earlier build is moved here first.
    static func sharedUrl() throws -> URL {
        let fileManager = FileManager.default
        let url = try fileManager.url(for: storageDirectory, in: .userDomainMask,
                                      appropriateFor: nil, create: true).appendingPathComponent(fileName)
        if let legacy = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                             appropriateFor: nil, create: false) {
            DatabaseRelocation.adopt(legacy.appendingPathComponent(fileName), into: url, fileManager: fileManager)
        }
        return url
    }

    static let fileName = "telly.sqlite"

    /// tvOS supports app-local files only under Caches (and tmp); Application
    /// Support is not a supported location on an Apple TV, so the file store
    /// could fail to open there and the app would silently run on the in-memory
    /// fallback, losing every channel on each cold launch (issue #17). Caches
    /// can still be purged while the app is not running; the playlist snapshot
    /// (``PlaylistSnapshotStore``) covers that case.
    #if os(tvOS)
    static let storageDirectory = FileManager.SearchPathDirectory.cachesDirectory
    #else
    static let storageDirectory = FileManager.SearchPathDirectory.applicationSupportDirectory
    #endif

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1-core") { db in
            try CoreSchema.createPlaylists(db)
            try CoreSchema.createChannels(db)
        }
        migrator.registerMigration("v2-epg") { db in
            try EpgSchema.createPrograms(db)
        }
        migrator.registerMigration("v3-history") { db in
            try HistorySchema.createWatchHistory(db)
        }
        migrator.registerMigration("v4-epg-sources") { db in
            try EpgSourceSchema.createEpgSources(db)
        }
        migrator.registerMigration("v5-custom-groups") { db in
            try CustomGroupSchema.createCustomGroups(db)
            try CustomGroupSchema.createCustomGroupMembers(db)
        }
        migrator.registerMigration("v6-vod") { db in
            try VodSchema.createVodItems(db)
            try VodSchema.createVodPositions(db)
        }
        migrator.registerMigration("v7-mylist") { db in
            try MyListSchema.createMyList(db)
        }
        return migrator
    }
}
