import 'dart:io';

import 'package:aquaverse_farmer_app/core/data/sent_photos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  var downloads = 0;
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('photos');
    downloads = 0;
  });
  tearDown(() => folder.delete(recursive: true));

  SentPhotos photos({bool online = true}) => SentPhotos(
        folder: () async => Directory('${folder.path}/sent'),
        download: (url, path) async {
          downloads++;
          await File(path).writeAsString('half');
          if (!online) throw const SocketException('gone');
          await File(path).writeAsString(url);
        },
      );

  test('a photo is downloaded once, even when its link changes', () async {
    await photos().open('m1', 'first link');
    final again = await photos().open('m1', 'second link');
    expect(await again.readAsString(), 'first link');
    expect(downloads, 1);
  });

  test('a photo that was just sent is not downloaded', () async {
    final sent = await File('${folder.path}/sent.jpg').writeAsString('mine');
    await photos().keep('m2', sent);
    expect(sent.existsSync(), isFalse);
    expect(await (await photos().open('m2', 'link')).readAsString(), 'mine');
    expect(downloads, 0);
  });

  test('a broken download is not taken for a photo', () async {
    await expectLater(photos(online: false).open('m3', 'link'), throwsA(isA<SocketException>()));
    expect(Directory('${folder.path}/sent').listSync(), isEmpty);
    expect(await (await photos().open('m3', 'link')).readAsString(), 'link');
  });

  test('only the newest are kept, and none after signing out', () async {
    for (var i = 0; i < 63; i++) {
      await photos().open('p$i', '$i');
    }
    expect(Directory('${folder.path}/sent').listSync(), hasLength(60));
    await photos().clear();
    expect(Directory('${folder.path}/sent').existsSync(), isFalse);
  });
}
