import Foundation
import SQLite3

public struct StorageError: LocalizedError {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

/// One connection owned by the UI store. Each user action commits atomically.
public final class Database {
    private var handle: OpaquePointer?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var revision = -1
    public init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else { throw failure() }
        sqlite3_busy_timeout(handle, 3000)
        try execute("PRAGMA foreign_keys=ON")
        let schema = try query("PRAGMA user_version").first?.first
        guard schema == "0" || schema == "1" else { throw StorageError("This database was created by a newer version of Propositi.") }
        try execute("BEGIN IMMEDIATE")
        do {
            try execute("CREATE TABLE IF NOT EXISTS habits(id TEXT PRIMARY KEY, position INTEGER NOT NULL, record TEXT NOT NULL)")
            try execute("CREATE TABLE IF NOT EXISTS checks(habit TEXT REFERENCES habits(id) ON DELETE CASCADE, day INTEGER NOT NULL, PRIMARY KEY(habit,day))")
            try execute("CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)")
            try execute("INSERT OR IGNORE INTO settings VALUES ('revision','0')")
            try execute("PRAGMA user_version=1")
            try execute("COMMIT")
        } catch { try? execute("ROLLBACK"); throw error }
    }
    deinit { sqlite3_close(handle) }
    private func failure() -> StorageError { StorageError(handle.map { String(cString: sqlite3_errmsg($0)) } ?? "Could not open the local database.") }
    private func query(_ sql: String, _ args: [String] = []) throws -> [[String]] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK else { throw failure() }
        defer { sqlite3_finalize(stmt) }
        for (index, arg) in args.enumerated() {
            let result = sqlite3_bind_text(stmt, Int32(index+1), arg, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            guard result == SQLITE_OK else { throw failure() }
        }
        var rows: [[String]] = []
        while true {
            switch sqlite3_step(stmt) {
            case SQLITE_ROW:
                rows.append((0..<sqlite3_column_count(stmt)).map { String(cString: sqlite3_column_text(stmt,$0)) })
            case SQLITE_DONE: return rows
            default: throw failure()
            }
        }
    }
    private func execute(_ sql: String, _ args: [String] = []) throws { _ = try query(sql,args) }
    private func json<T: Encodable>(_ value: T) throws -> String { String(decoding: try encoder.encode(value), as: UTF8.self) }
    public func load() throws -> Tracker {
        try execute("BEGIN")
        do {
            var model = Tracker()
            let newRevision = try query("SELECT value FROM settings WHERE key='revision'")[0][0]
            model.habits = try query("SELECT id,record FROM habits ORDER BY position,id").map { row in
                let habit = try decoder.decode(Habit.self, from: Data(row[1].utf8))
                guard habit.id.uuidString == row[0] else { throw TrackerError.invalidBackup }
                return habit
            }
            model.checks = Set(try query("SELECT habit,day FROM checks").map {
                guard let id = UUID(uuidString: $0[0]), let raw = Int($0[1]) else { throw TrackerError.invalidBackup }
                return Check(id,Day(raw))
            })
            if let value = try query("SELECT value FROM settings WHERE key='reminders'").first?.first {
                model.reminders = try decoder.decode([Reminder].self, from: Data(value.utf8))
            }
            try model.validate()
            guard let number = Int(newRevision) else { throw TrackerError.invalidBackup }
            try execute("COMMIT")
            revision = number
            return model
        } catch { try? execute("ROLLBACK"); throw error }
    }
    public func save(_ new: Tracker, replacing old: Tracker) throws {
        try new.validate()
        try execute("BEGIN IMMEDIATE")
        do {
            guard try query("SELECT value FROM settings WHERE key='revision'").first?.first == String(revision) else {
                throw StorageError("Another window or process saved changes. The tracker has been refreshed. Please try again.")
            }
            let oldRows = Dictionary(uniqueKeysWithValues: old.habits.enumerated().map { ($0.element.id, ($0.offset, $0.element)) })
            let newIDs = Set(new.habits.map(\.id))
            for id in oldRows.keys where !newIDs.contains(id) { try execute("DELETE FROM habits WHERE id=?", [id.uuidString]) }
            for (index, habit) in new.habits.enumerated() {
                if let prior = oldRows[habit.id], prior.0 == index && prior.1 == habit { continue }
                try execute("INSERT INTO habits VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET position=excluded.position, record=excluded.record",
                            [habit.id.uuidString, String(index), try json(habit)])
            }
            for check in old.checks.subtracting(new.checks) {
                try execute("DELETE FROM checks WHERE habit=? AND day=?", [check.habit.uuidString,String(check.day.raw)])
            }
            for check in new.checks.subtracting(old.checks) {
                try execute("INSERT INTO checks VALUES(?,?)", [check.habit.uuidString,String(check.day.raw)])
            }
            if new.reminders != old.reminders {
                try execute("INSERT OR REPLACE INTO settings VALUES('reminders',?)", [try json(new.reminders)])
            }
            try execute("UPDATE settings SET value=? WHERE key='revision'", [String(revision+1)])
            try execute("COMMIT"); revision += 1
        } catch { try? execute("ROLLBACK"); throw error }
    }
}
