//
//  SQLiteDatabase.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SQLite3

/// A thread-safe wrapper around the SQLite C API.
///
/// Manages a single database connection with WAL journal mode and memory-mapped I/O.
/// All operations are serialized by a recursive lock: transactions via ``transaction(_:)``,
/// plain SQL via ``execute(_:)`` and statements via ``withStatement(_:_:)``, which keeps
/// prepare/bind/step/finalize inside the same critical section.
///
/// Instances are shared by path: calling ``database(at:)`` with the same path
/// returns the same connection, avoiding redundant opens and file descriptors.
///
/// `@unchecked Sendable`: all access to `db` is serialized by `lock`. An `actor` is
/// deliberately not used here — making ``transaction(_:)`` `async` would let the actor
/// re-enter between `BEGIN` and `COMMIT`, breaking transaction atomicity.
class SQLiteDatabase: @unchecked Sendable {
    /// `@unchecked Sendable`: the `instances` map is guarded by `lock`.
    private final class InstanceRegistry: @unchecked Sendable {
        private let lock = NSLock()
        private var instances: [String: SQLiteDatabase] = [:]

        func database(at path: String) -> SQLiteDatabase {
            lock.withLock {
                if let existing = instances[path] {
                    return existing
                }
                let database = SQLiteDatabase(path: path)
                instances[path] = database
                return database
            }
        }
    }

    private var db: OpaquePointer?
    private let dbPath: String
    /// Serializes all database work. Recursive, so a ``transaction(_:)`` block can re-enter
    /// through ``withStatement(_:_:)`` / ``execute(_:)`` without deadlocking, keeping the
    /// statement inside the surrounding transaction.
    private let lock = NSRecursiveLock()

    private static let instanceRegistry = InstanceRegistry()

    /// Returns a shared `SQLiteDatabase` instance for the given file path.
    ///
    /// The instance is lazily created on first access and reused thereafter.
    /// The connection is not closed until the process exits.
    ///
    /// - Parameter path: The file path of the SQLite database.
    /// - Returns: A shared database instance.
    static func database(at path: String) -> SQLiteDatabase {
        instanceRegistry.database(at: path)
    }

    private init(path: String) {
        dbPath = path
    }

    private func sync<T>(_ block: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try block()
    }

    /// Opens the database connection.
    ///
    /// Enables WAL journal mode and memory-mapped I/O after opening.
    func open() throws {
        try sync {
            guard db == nil else { return }

            let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
            var tempDb: OpaquePointer?
            let result = sqlite3_open_v2(dbPath, &tempDb, flags, nil)

            guard result == SQLITE_OK, let openedDb = tempDb else {
                let errorMessage = tempDb.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
                if let dbToClose = tempDb {
                    sqlite3_close(dbToClose)
                }
                throw GlobalError.validation(
                    i18nKey: "error.validation.database_open_failed",
                    level: .notification,
                    message: "Failed to open database at path=\(dbPath), sqlite3 result=\(result), error=\(errorMessage)",
                )
            }

            self.db = openedDb
            try enableWALMode()
            try enableMmap()
            AppLog.game.debug("SQLite database opened: \(self.dbPath)")
        }
    }

    private func enableWALMode() throws {
        guard let db else { return }

        let result = sqlite3_exec(db, "PRAGMA journal_mode=WAL;", nil, nil, nil)
        guard result == SQLITE_OK else {
            let errorMessage = String(cString: sqlite3_errmsg(db))
            throw GlobalError.validation(
                i18nKey: "error.validation.wal_mode_failed",
                level: .notification,
                message: "Failed to enable WAL mode on \(dbPath): \(errorMessage)",
            )
        }

        sqlite3_exec(db, "PRAGMA wal_autocheckpoint=1000;", nil, nil, nil)

        AppLog.game.debug("WAL mode enabled")
    }

    private func enableMmap() throws {
        guard let db else { return }

        let mmapSize = 64 * 1024 * 1024
        let sql = "PRAGMA mmap_size=\(mmapSize);"

        let result = sqlite3_exec(db, sql, nil, nil, nil)
        guard result == SQLITE_OK else {
            let errorMessage = String(cString: sqlite3_errmsg(db))
            throw GlobalError.validation(
                i18nKey: "error.validation.mmap_failed",
                level: .notification,
                message: "Failed to enable mmap on \(dbPath) with size \(mmapSize): \(errorMessage)",
            )
        }

        AppLog.game.debug("mmap enabled (64MB)")
    }

    /// Executes a block within a database transaction.
    ///
    /// The transaction is committed if the block succeeds, or rolled back if it throws.
    ///
    /// - Parameter block: The work to perform inside the transaction.
    /// - Returns: The value produced by the block.
    func transaction<T>(_ block: () throws -> T) throws -> T {
        try sync {
            guard let db else {
                throw GlobalError.validation(
                    i18nKey: "error.validation.database_not_open",
                    level: .notification,
                    message: "Database not open when starting transaction on \(dbPath)",
                )
            }

            var result = sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil)
            guard result == SQLITE_OK else {
                let errorMessage = String(cString: sqlite3_errmsg(db))
                throw GlobalError.validation(
                    i18nKey: "error.validation.transaction_begin_failed",
                    level: .notification,
                    message: "Failed to begin transaction on \(dbPath): \(errorMessage)",
                )
            }

            do {
                let value = try block()

                result = sqlite3_exec(db, "COMMIT;", nil, nil, nil)
                guard result == SQLITE_OK else {
                    let errorMessage = String(cString: sqlite3_errmsg(db))
                    throw GlobalError.validation(
                        i18nKey: "error.validation.transaction_commit_failed",
                        level: .notification,
                        message: "Failed to commit transaction on \(dbPath): \(errorMessage)",
                    )
                }

                return value
            } catch {
                sqlite3_exec(db, "ROLLBACK;", nil, nil, nil)
                throw error
            }
        }
    }

    /// Executes a SQL statement that does not return results.
    ///
    /// - Parameter sql: The SQL statement to execute.
    func execute(_ sql: String) throws {
        try sync {
            guard let db else {
                throw GlobalError.validation(
                    i18nKey: "error.validation.database_not_open",
                    level: .notification,
                    message: "Database not open when executing SQL on \(dbPath)",
                )
            }

            var errorMessage: UnsafeMutablePointer<CChar>?
            let result = sqlite3_exec(db, sql, nil, nil, &errorMessage)

            if result != SQLITE_OK {
                let message = errorMessage.map { String(cString: $0) } ?? "Unknown error"
                sqlite3_free(errorMessage)
                throw GlobalError.validation(
                    i18nKey: "error.validation.sql_execution_failed",
                    level: .notification,
                    message: "Failed to execute SQL on \(dbPath): \(message)",
                )
            }
        }
    }

    /// Executes `sql` with a single string binding inside a transaction.
    ///
    /// - Parameters:
    ///   - sql: The SQL statement to execute.
    ///   - binding: The value bound to the statement's first parameter.
    func execute(_ sql: String, binding: String) throws {
        try transaction {
            try withStatement(sql) { statement in
                Self.bind(statement, index: 1, value: binding)
                try stepDone(statement)
            }
        }
    }

    /// Runs `body` with a prepared statement, entirely inside the database's critical section.
    ///
    /// Preparing, binding, stepping and finalizing happen while holding `lock`, so a statement
    /// can never run between the `BEGIN` and the `COMMIT` of a transaction, and two callers can
    /// never step statements concurrently. Calling this from within ``transaction(_:)``
    /// re-acquires the recursive lock instead of deadlocking, keeping the statement inside the
    /// surrounding transaction.
    ///
    /// - Parameters:
    ///   - sql: The SQL statement to prepare.
    ///   - body: The work to perform with the prepared statement.
    /// - Returns: The value produced by `body`.
    func withStatement<T>(_ sql: String, _ body: (OpaquePointer) throws -> T) throws -> T {
        try sync {
            let statement = try prepareLocked(sql)
            defer { sqlite3_finalize(statement) }
            return try body(statement)
        }
    }

    /// Prepares a SQL statement. Must be called while holding `lock`; use ``withStatement(_:_:)``.
    private func prepareLocked(_ sql: String) throws -> OpaquePointer {
        guard let db else {
            throw GlobalError.validation(
                i18nKey: "error.validation.database_not_open",
                level: .notification,
                message: "Database not open when preparing SQL on \(dbPath)",
            )
        }

        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(db, sql, -1, &statement, nil)

        guard result == SQLITE_OK, let stmt = statement else {
            let errorMessage = String(cString: sqlite3_errmsg(db))
            throw GlobalError.validation(
                i18nKey: "error.validation.sql_prepare_failed",
                level: .notification,
                message: "Failed to prepare SQL on \(dbPath): \(errorMessage)",
            )
        }

        return stmt
    }

    /// Steps a prepared statement, throwing unless it completes with `SQLITE_DONE`.
    ///
    /// Intended to be called from within ``withStatement(_:_:)`` or ``transaction(_:)``.
    ///
    /// - Parameter statement: A prepared statement that is expected to produce no rows.
    /// - Throws: A ``GlobalError`` when `sqlite3_step` does not return `SQLITE_DONE`.
    func stepDone(_ statement: OpaquePointer) throws {
        let result = sqlite3_step(statement)
        guard result == SQLITE_DONE else {
            let errorMessage = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Database not open"
            throw GlobalError.validation(
                i18nKey: "error.validation.sql_execution_failed",
                level: .notification,
                message: "SQLite step failed, expected SQLITE_DONE. Error: \(errorMessage)",
            )
        }
    }

    /// The underlying database pointer.
    var database: OpaquePointer? {
        sync { db }
    }
}

extension SQLiteDatabase {
    private static let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /// Binds a string value to a statement parameter.
    static func bind(_ statement: OpaquePointer, index: Int32, value: String?) {
        if let value {
            sqlite3_bind_text(statement, index, value, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_null(statement, index)
        }
    }

    /// Binds an integer value to a statement parameter.
    static func bind(_ statement: OpaquePointer, index: Int32, value: Int) {
        sqlite3_bind_int64(statement, index, Int64(value))
    }

    /// Binds a date value to a statement parameter, stored as a Unix timestamp.
    static func bind(_ statement: OpaquePointer, index: Int32, value: Date) {
        sqlite3_bind_double(statement, index, value.timeIntervalSince1970)
    }

    /// Binds binary data to a statement parameter.
    static func bind(_ statement: OpaquePointer, index: Int32, data: Data) {
        _ = data.withUnsafeBytes { bytes in
            sqlite3_bind_blob(statement, index, bytes.baseAddress, Int32(data.count), SQLITE_TRANSIENT)
        }
    }

    /// Reads a string value from a result column.
    static func stringColumn(_ statement: OpaquePointer, index: Int32) -> String? {
        guard let text = sqlite3_column_text(statement, index) else { return nil }
        return String(cString: text)
    }

    /// Reads an integer value from a result column.
    static func intColumn(_ statement: OpaquePointer, index: Int32) -> Int {
        Int(sqlite3_column_int64(statement, index))
    }

    /// Reads a date value from a result column, interpreted as a Unix timestamp.
    static func dateColumn(_ statement: OpaquePointer, index: Int32) -> Date {
        let timestamp = sqlite3_column_double(statement, index)
        return Date(timeIntervalSince1970: timestamp)
    }

    /// Reads binary data from a result column.
    static func dataColumn(_ statement: OpaquePointer, index: Int32) -> Data? {
        guard let blob = sqlite3_column_blob(statement, index) else { return nil }
        let length = sqlite3_column_bytes(statement, index)
        return Data(bytes: blob, count: Int(length))
    }
}
