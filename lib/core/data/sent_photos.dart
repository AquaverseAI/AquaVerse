import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Sent photos, kept on this phone so that they appear at once and are not
/// downloaded again on every visit. Android may clear them when space is short.
class SentPhotos {
  const SentPhotos({
    Future<Directory> Function() folder = _cacheFolder,
    Future<void> Function(String url, String path) download = _get,
  })  : _folder = folder,
        _download = download;

  static const _keep = 60;

  final Future<Directory> Function() _folder;
  final Future<void> Function(String url, String path) _download;

  static Future<Directory> _cacheFolder() async =>
      Directory(p.join((await getApplicationCacheDirectory()).path, 'sent_photos'));

  static Future<void> _get(String url, String path) => Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
      )).download(url, path);

  Future<File> _file(String id) async =>
      File(p.join((await (await _folder()).create(recursive: true)).path, '$id.jpg'));

  /// The photo that was just sent does not have to come back.
  Future<void> keep(String id, File sent) async {
    try {
      await sent.copy((await _file(id)).path);
      await _prune();
    } on FileSystemException {
      // A full phone. The server has the photo, so it can be downloaded later.
    }
    await sent.delete();
  }

  Future<File> open(String id, String url) async {
    final file = await _file(id);
    if (file.existsSync()) return file;
    // Under another name until complete: half a photo must not count as one.
    final part = '${file.path}.${DateTime.now().microsecondsSinceEpoch}.part';
    try {
      await _download(url, part);
      final done = await File(part).rename(file.path);
      await _prune();
      return done;
    } on Object {
      final left = File(part);
      if (left.existsSync()) await left.delete();
      rethrow;
    }
  }

  Future<void> clear() async {
    final folder = await _folder();
    if (folder.existsSync()) await folder.delete(recursive: true);
  }

  Future<void> _prune() async {
    final files = [
      for (final f in (await _folder()).listSync())
        if (f is File && f.path.endsWith('.jpg')) f,
    ];
    if (files.length <= _keep) return;
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (final old in files.skip(_keep)) {
      await old.delete();
    }
  }
}
