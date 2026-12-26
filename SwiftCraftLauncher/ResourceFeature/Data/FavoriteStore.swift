//
//  FavoriteStore.swift
//  ResourceFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import Observation
import SQLite3

/// Manages a local SQLite-backed collection of favorited Modrinth projects.
///
/// Maintains an in-memory map `[type: Set<id>]` on the main actor for SwiftUI
/// observations; all SQLite access runs on a private actor.
@MainActor
@Observable
final class FavoriteStore {
    private let database = FavoriteDatabase()
    private var isLoaded = false

    /// All favorite project IDs grouped by type, kept in sync with the database.
    var favoriteIds: [String: Set<String>] = [:]

    init() { }

    /// Loads all favorite IDs from the database into memory once.
    func loadIfNeeded() async {
        guard !isLoaded else { return }
        isLoaded = true
        guard let ids = try? await database.loadAllIds() else { return }
        favoriteIds = ids
    }

    /// Adds a favorite entry and updates the in-memory map.
    func addFavorite(id: String, type: String) async throws {
        try await database.addFavorite(id: id, type: type)
        favoriteIds[type, default: []].insert(id)
    }

    /// Removes a favorite entry for a specific type and updates the in-memory map.
    func removeFavorite(id: String, type: String) async throws {
        try await database.removeFavorite(id: id, type: type)
        favoriteIds[type]?.remove(id)
        if favoriteIds[type]?.isEmpty == true {
            favoriteIds.removeValue(forKey: type)
        }
    }

    /// Checks whether a project is favorited for a given type using the in-memory map.
    func isFavorite(id: String, type: String) -> Bool {
        favoriteIds[type]?.contains(id) ?? false
    }

    /// Returns one page of favorite IDs for a type and data source.
    ///
    /// IDs are ordered ascending and paged with a keyset cursor (`after`), so
    /// removing a favorite cannot shift the next page and cause skipped or
    /// duplicated entries.
    /// - Parameters:
    ///   - type: The resource type (for example `mod`).
    ///   - dataSource: The provider whose project IDs should be returned.
    ///   - after: The last ID of the previously loaded page, or `nil` for the
    ///     first page.
    ///   - limit: The maximum number of IDs to return. Must be greater than zero.
    /// - Returns: The next page of favorite IDs, ordered ascending, and whether more IDs follow.
    func favoriteIdsPage(
        type: String,
        dataSource: DataSource,
        after: String?,
        limit: Int,
    ) async -> (ids: [String], hasMore: Bool) {
        await database.favoriteIdsPage(
            type: type,
            dataSource: dataSource,
            after: after,
            limit: limit,
        )
    }
}

/// Serializes SQLite access for ``FavoriteStore`` off the main actor.
private actor FavoriteDatabase {
    private let db: SQLiteDatabase
    private let tableName = AppConstants.DatabaseTables.favorites
    private var isInitialized = false

    private let createTableSQL: String
    private let insertSQL: String
    private let deleteSQL: String
    private let selectAllIdsSQL: String

    init() {
        db = SQLiteDatabase.database(at: AppPaths.gameVersionDatabase.path)
        createTableSQL = """
        CREATE TABLE IF NOT EXISTS \(tableName) (
            id TEXT NOT NULL,
            type TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            PRIMARY KEY (id, type)
        );
        """
        insertSQL = """
        INSERT OR REPLACE INTO \(tableName)
        (id, type, created_at, updated_at)
        VALUES (?, ?,
            COALESCE((SELECT created_at FROM \(tableName) WHERE id = ? AND type = ?), ?),
            ?)
        """
        deleteSQL = "DELETE FROM \(tableName) WHERE id = ? AND type = ?"
        selectAllIdsSQL = "SELECT id, type FROM \(tableName)"
    }

    func addFavorite(id: String, type: String) throws {
        try ensureInitialized()
        let now = Date()
        try db.transaction {
            try db.withStatement(insertSQL) { statement in
                SQLiteDatabase.bind(statement, index: 1, value: id)
                SQLiteDatabase.bind(statement, index: 2, value: type)
                SQLiteDatabase.bind(statement, index: 3, value: id)
                SQLiteDatabase.bind(statement, index: 4, value: type)
                SQLiteDatabase.bind(statement, index: 5, value: now)
                SQLiteDatabase.bind(statement, index: 6, value: now)
                try db.stepDone(statement)
            }
        }
    }

    func removeFavorite(id: String, type: String) throws {
        try ensureInitialized()
        try db.transaction {
            try db.withStatement(deleteSQL) { statement in
                SQLiteDatabase.bind(statement, index: 1, value: id)
                SQLiteDatabase.bind(statement, index: 2, value: type)
                try db.stepDone(statement)
            }
        }
    }

    func loadAllIds() throws -> [String: Set<String>] {
        try ensureInitialized()
        let pairs: [(id: String, type: String)]
        do {
            pairs = try db.withStatement(selectAllIdsSQL) { statement -> [(String, String)] in
                var result: [(String, String)] = []
                while sqlite3_step(statement) == SQLITE_ROW {
                    if let id = SQLiteDatabase.stringColumn(statement, index: 0),
                       let type = SQLiteDatabase.stringColumn(statement, index: 1) {
                        result.append((id, type))
                    }
                }
                return result
            }
        } catch {
            return [:]
        }
        var map: [String: Set<String>] = [:]
        for (id, type) in pairs {
            map[type, default: []].insert(id)
        }
        return map
    }

    func favoriteIdsPage(
        type: String,
        dataSource: DataSource,
        after: String?,
        limit: Int,
    ) -> (ids: [String], hasMore: Bool) {
        try? ensureInitialized()

        let sourceFilter = dataSource == .curseforge
            ? "substr(id, 1, 3) = 'cf-'"
            : "substr(id, 1, 3) <> 'cf-'"
        let afterClause = after == nil ? "" : "AND id > ?"
        let sql = """
        SELECT id FROM \(tableName)
        WHERE type = ? AND \(sourceFilter) \(afterClause)
        ORDER BY id ASC
        LIMIT ?;
        """

        do {
            return try db.withStatement(sql) { statement in
                var index: Int32 = 1
                SQLiteDatabase.bind(statement, index: index, value: type)
                index += 1
                if let after {
                    SQLiteDatabase.bind(statement, index: index, value: after)
                    index += 1
                }
                let fetchLimit = limit + 1
                SQLiteDatabase.bind(statement, index: index, value: fetchLimit)

                var ids: [String] = []
                ids.reserveCapacity(fetchLimit)
                while sqlite3_step(statement) == SQLITE_ROW {
                    if let id = SQLiteDatabase.stringColumn(statement, index: 0) {
                        ids.append(id)
                    }
                }
                let hasMore = ids.count > limit
                if hasMore {
                    ids.removeLast()
                }
                return (ids, hasMore)
            }
        } catch {
            return ([], false)
        }
    }

    private func ensureInitialized() throws {
        guard !isInitialized else { return }
        try FileManager.default.createDirectory(
            at: AppPaths.dataDirectory,
            withIntermediateDirectories: true,
        )
        try db.open()
        try db.execute(createTableSQL)
        try? db.execute(
            "DROP INDEX IF EXISTS idx_favorites_type;",
        )
        try? db.execute(
            "CREATE INDEX IF NOT EXISTS idx_favorites_type_id ON \(tableName)(type, id);",
        )
        isInitialized = true
    }
}
