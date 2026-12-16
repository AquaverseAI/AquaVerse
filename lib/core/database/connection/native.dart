import 'dart:io';
import 'dart:isolate';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'encryption.dart';

LazyDatabase openConnection(String? accountId) {
  return LazyDatabase(() async {
    if (accountId == null) return NativeDatabase.memory();
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'aquaverse-$accountId.sqlite'));
    final guard = await File('${file.path}.lock').open(mode: FileMode.append);
    await guard.lock(FileLock.exclusive);
    try {
      const storage = FlutterSecureStorage();
      final keyName = 'aquaverse_db_key_$accountId';
      var key = await storage.read(key: keyName);
      if (key == null) {
        if (file.existsSync() && !isPlainSqlite(file)) {
          throw StateError('Encrypted local database key unavailable');
        }
        key = newDatabaseKey();
        await storage.write(key: keyName, value: key);
      }
      final dbKey = key;
      await Isolate.run(() => migratePlainDatabase(file, dbKey));
      sqlite3.tempDirectory = (await getTemporaryDirectory()).path;
      return NativeDatabase.createInBackground(
        file,
        setup: (db) {
          keyDatabase(db, dbKey);
          db.execute('PRAGMA temp_store=MEMORY');
        },
      );
    } finally {
      await guard.unlock();
      await guard.close();
    }
  });
}
