import Foundation

/// Moves a SQLite database (and its WAL/SHM side files) from a legacy location
/// into the current one — used when the tvOS store moved from Application
/// Support to Caches. A no-op when both paths are the same, the legacy file is
/// absent, or a database already exists at the destination (never clobbers).
enum DatabaseRelocation {
    static let sideSuffixes = ["", "-wal", "-shm"]

    static func adopt(_ legacy: URL, into destination: URL, fileManager: FileManager = .default) {
        guard legacy.standardizedFileURL != destination.standardizedFileURL,
              fileManager.fileExists(atPath: legacy.path),
              !fileManager.fileExists(atPath: destination.path) else { return }
        for suffix in sideSuffixes where fileManager.fileExists(atPath: legacy.path + suffix) {
            try? fileManager.moveItem(atPath: legacy.path + suffix, toPath: destination.path + suffix)
        }
    }
}
