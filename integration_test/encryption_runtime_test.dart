import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:aquaverse_farmer_app/core/database/connection/encryption.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android SQLCipher preserves legacy data and blocks wrong keys', (
    tester,
  ) async {
    final dir = await Directory.systemTemp.createTemp('cipher-test');
    try {
      final file = File('${dir.path}/fixture.sqlite');
      final original = sqlite3.open(file.path);
      requireCipher(original);
      original.execute('CREATE TABLE records (note TEXT)');
      original.execute("INSERT INTO records VALUES ('fixture only')");
      original.close();
      final key = newDatabaseKey();
      migratePlainDatabase(file, key);
      expect(isPlainSqlite(file), isFalse);
      final db = sqlite3.open(file.path);
      keyDatabase(db, key);
      expect(
        db.select('SELECT note FROM records').single['note'],
        'fixture only',
      );
      db.close();
      expect(() => verifyEncrypted(file, newDatabaseKey()), throwsA(anything));
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
