import 'dart:io';
import 'dart:math';
import 'package:sqlite3/sqlite3.dart';

String newDatabaseKey() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

bool isPlainSqlite(File file) {
  if (!file.existsSync() || file.lengthSync() < 16) return false;
  final handle = file.openSync();
  try {
    return String.fromCharCodes(handle.readSync(16)) == 'SQLite format 3\u0000';
  } finally {
    handle.closeSync();
  }
}

void requireCipher(Database db) {
  if (db.select('PRAGMA cipher_version').isEmpty) {
    throw StateError('Encrypted database support unavailable');
  }
}

void keyDatabase(Database db, String key) {
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(key)) {
    throw StateError('Invalid local database key');
  }
  requireCipher(db);
  db.execute('PRAGMA key = "x\'$key\'"');
  db.select(
    'SELECT count(*) FROM sqlite_master',
  ); // reject invalid keys immediately
}

void verifyEncrypted(File file, String key) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    keyDatabase(db, key);
    final result = db.select('PRAGMA integrity_check');
    if (result.length != 1 || result.first.values.first != 'ok') {
      throw StateError('Encrypted database integrity check failed');
    }
  } finally {
    db.close();
  }
}

/// Export an account-specific legacy database to a verified encrypted file.
/// Original remains intact until the export and integrity checks succeed.
void migratePlainDatabase(File file, String key) {
  final temporary = File('${file.path}.encrypting');
  final recovery = File('${file.path}.migration-recovery');
  if (!file.existsSync() && recovery.existsSync()) {
    // Interrupted atomic swap: recover from the original before trying again.
    recovery.renameSync(file.path);
  }
  if (file.existsSync() && !isPlainSqlite(file)) {
    verifyEncrypted(file, key);
    if (recovery.existsSync()) recovery.deleteSync();
    if (temporary.existsSync()) temporary.deleteSync();
    return;
  }
  if (!file.existsSync()) return;
  if (temporary.existsSync()) temporary.deleteSync();
  final src = sqlite3.open(file.path);
  try {
    requireCipher(src);
    final checkpoint = src.select('PRAGMA wal_checkpoint(TRUNCATE)');
    if (checkpoint.isNotEmpty && checkpoint.first.values.first != 0) {
      throw StateError('Database busy during encryption migration');
    }
    final version = src.select('PRAGMA user_version').first.values.first as int;
    final tables = src.select(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
    );
    src.execute('ATTACH DATABASE ? AS encrypted KEY ?', [
      temporary.path,
      "x'$key'",
    ]);
    // SQLCipher's KEY string in ATTACH treats x'...' as a raw key.
    src.select("SELECT sqlcipher_export('encrypted')");
    src.execute('PRAGMA encrypted.user_version = $version');
    for (final row in tables) {
      final escaped = (row['name'] as String).replaceAll('"', '""');
      final before = src
          .select('SELECT count(*) FROM main."$escaped"')
          .first
          .values
          .first;
      final after = src
          .select('SELECT count(*) FROM encrypted."$escaped"')
          .first
          .values
          .first;
      if (before != after) {
        throw StateError('Encryption migration record count mismatch');
      }
    }
    src.execute('DETACH DATABASE encrypted');
  } finally {
    src.close();
  }
  verifyEncrypted(temporary, key);
  if (recovery.existsSync()) {
    throw StateError('Previous migration recovery file exists');
  }
  file.renameSync(recovery.path);
  try {
    temporary.renameSync(file.path);
    verifyEncrypted(file, key);
  } catch (_) {
    if (file.existsSync()) file.deleteSync();
    recovery.renameSync(file.path);
    rethrow;
  }
  // Only remove the original after a verified encrypted replacement exists.
  recovery.deleteSync();
  for (final suffix in ['-wal', '-shm', '-journal']) {
    final sidecar = File('${file.path}$suffix');
    if (sidecar.existsSync()) sidecar.deleteSync();
  }
}
