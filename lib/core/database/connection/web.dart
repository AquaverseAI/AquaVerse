// ignore_for_file: deprecated_member_use
import 'package:drift/drift.dart';
import 'package:drift/web.dart';

LazyDatabase openConnection(String? accountId) {
  return LazyDatabase(() async {
    return WebDatabase('aquaverse-${accountId ?? 'signed-out'}');
  });
}
