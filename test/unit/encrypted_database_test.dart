import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:aquaverse_farmer_app/core/database/connection/encryption.dart';

void main() {
  test(
    'legacy records migrate and wrong key cannot open the encrypted DB',
    () async {
      final dir = await Directory.systemTemp.createTemp('aquaverse-cipher');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/pond.sqlite');
      final db = sqlite3.open(file.path);
      requireCipher(db);
      db.execute('CREATE TABLE notes (value TEXT NOT NULL)');
      db.execute("INSERT INTO notes VALUES ('fixture-private-pond-record')");
      db.execute('PRAGMA user_version=5');
      db.close();
      expect(isPlainSqlite(file), isTrue);
      final key = newDatabaseKey();
      migratePlainDatabase(file, key);
      expect(isPlainSqlite(file), isFalse);
      expect(File('${file.path}.migration-recovery').existsSync(), isFalse);
      expect(
        String.fromCharCodes(file.readAsBytesSync()),
        isNot(contains('fixture-private-pond-record')),
      );
      final opened = sqlite3.open(file.path);
      keyDatabase(opened, key);
      expect(
        opened.select('SELECT value FROM notes').single['value'],
        'fixture-private-pond-record',
      );
      expect(opened.select('PRAGMA user_version').single.values.first, 5);
      opened.close();
      expect(() => verifyEncrypted(file, newDatabaseKey()), throwsA(anything));
    },
  );
}
