import CSQLite
import Foundation
import MockPackerContracts

/// Owned by one ChecklistStore actor. No SQLite handle or borrowed buffer escapes.
final class ChecklistDatabase {
  private let db: OpaquePointer
  init(directory: URL) throws {
    var folder = directory.appendingPathComponent("MockPackerChecklists", isDirectory: true)
    let fm = FileManager.default
    var permissions: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
    #if os(iOS)
      permissions[.protectionKey] = FileProtectionType.complete
    #endif
    try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: permissions)
    try fm.setAttributes(permissions, ofItemAtPath: folder.path)
    #if os(iOS)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try folder.setResourceValues(values)
    #endif
    let path = folder.appendingPathComponent("packing.sqlite").path
    var pointer: OpaquePointer?
    guard
      sqlite3_open_v2(
        path, &pointer, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil)
        == SQLITE_OK, let pointer
    else {
      sqlite3_close(pointer)
      throw OfflineError.storage
    }
    db = pointer
    permissions[.posixPermissions] = 0o600
    try fm.setAttributes(permissions, ofItemAtPath: path)
    try execute(
      "PRAGMA journal_mode=DELETE; PRAGMA synchronous=FULL; PRAGMA secure_delete=ON; PRAGMA temp_store=MEMORY"
    )
    try transaction {
      let version = try statement("PRAGMA user_version") { stmt in
        guard sqlite3_step(stmt) == SQLITE_ROW else { throw OfflineError.storage }
        return sqlite3_column_int(stmt, 0)
      }
      guard version <= 2 else { throw OfflineError.newerSchema }
      if version == 0 {
        try execute(
          "CREATE TABLE checklist(account TEXT NOT NULL, trip TEXT NOT NULL, snapshot BLOB NOT NULL, PRIMARY KEY(account,trip))"
        )
      }
      if version < 2 {
        try execute("ALTER TABLE checklist ADD COLUMN outbox BLOB; PRAGMA user_version=2")
      }
    }
  }
  deinit { sqlite3_close(db) }
  private func execute(_ sql: String) throws {
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw OfflineError.storage }
  }
  private func statement<T>(_ sql: String, _ work: (OpaquePointer) throws -> T) throws -> T {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
      throw OfflineError.storage
    }
    defer { sqlite3_finalize(stmt) }
    return try work(stmt)
  }
  private func transaction<T>(_ work: () throws -> T) throws -> T {
    try execute("BEGIN IMMEDIATE")
    do {
      let result = try work()
      try execute("COMMIT")
      return result
    } catch {
      try? execute("ROLLBACK")
      throw error
    }
  }
  // Only canonical UUID values are interpolated. All user content is bound as blobs.
  private func key(_ key: ChecklistKey) -> String {
    "account='\(key.user.uuidString)' AND trip='\(key.trip.uuidString)'"
  }
  func load(_ scope: ChecklistKey) throws -> Cache? {
    try statement("SELECT snapshot,outbox FROM checklist WHERE " + key(scope)) { stmt in
      switch sqlite3_step(stmt) {
      case SQLITE_DONE: return nil
      case SQLITE_ROW:
        func read<T: Decodable>(_ index: Int32, _ type: T.Type) throws -> T {
          guard let buffer = sqlite3_column_blob(stmt, index) else { throw OfflineError.storage }
          let data = Data(bytes: buffer, count: Int(sqlite3_column_bytes(stmt, index)))
          do { return try JSONDecoder().decode(type, from: data) } catch {
            throw OfflineError.storage
          }
        }
        let snapshot = try read(0, ChecklistSnapshot.self)
        guard snapshot.key == scope else { throw OfflineError.wrongScope }
        let queue = sqlite3_column_type(stmt, 1) == SQLITE_NULL ? [] : try read(1, [Pending].self)
        guard queue.allSatisfy({ $0.request.key == scope }) else { throw OfflineError.wrongScope }
        guard Set(snapshot.items.map(\.id)).count == snapshot.items.count,
          snapshot.items.allSatisfy({ $0.revision >= 0 }),
          Set(queue.map { $0.request.id }).count == queue.count,
          Set(queue.map { $0.request.item }).count == queue.count,
          queue.allSatisfy({ $0.request.expectedRevision >= 0 && (0...6).contains($0.attempts) })
        else { throw OfflineError.storage }
        return Cache(snapshot: snapshot, pending: queue)
      default: throw OfflineError.storage
      }
    }
  }
  func update<T>(_ scope: ChecklistKey, _ body: (inout Cache?) throws -> T) throws -> T {
    try transaction {
      var cache = try load(scope)
      let result = try body(&cache)
      guard let cache, cache.snapshot.key == scope else { throw OfflineError.wrongScope }
      let sql =
        "INSERT OR REPLACE INTO checklist(account,trip,snapshot,outbox) VALUES ('\(scope.user.uuidString)','\(scope.trip.uuidString)',?,?)"
      try statement(sql) { stmt in
        for (i, data) in try [
          JSONEncoder().encode(cache.snapshot), JSONEncoder().encode(cache.pending),
        ].enumerated() {
          let code = data.withUnsafeBytes { buffer in
            sqlite3_bind_blob(
              stmt, Int32(i + 1), buffer.baseAddress, Int32(buffer.count),
              unsafeBitCast(-1, to: sqlite3_destructor_type.self))
          }
          guard code == SQLITE_OK else { throw OfflineError.storage }
        }
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw OfflineError.storage }
      }
      return result
    }
  }
  func purge(_ scope: ChecklistKey) throws {
    try execute("DELETE FROM checklist WHERE " + key(scope))
  }
  func purgeAccount(_ user: UUID) throws {
    try execute("DELETE FROM checklist WHERE account='\(user.uuidString)'")
  }
}
