import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

final bhashiniTtsServiceProvider = Provider<BhashiniTtsService>((ref) {
  final service = BhashiniTtsService();
  ref.onDispose(() {
    service.stop();
  });
  return service;
});

class BhashiniTtsService {
  final FlutterTts _tts = FlutterTts();
  Future<bool> speakText({
    required String text,
    required String langCode,
  }) async {
    if (text.trim().isEmpty) return false;
    try {
      await _tts.stop();
      final supported = await _tts.getLanguages;
      final requested = langCode.toLowerCase().replaceAll('_', '-');
      final tags = supported is List
          ? supported.whereType<String>().toList()
          : <String>[];
      final matching = tags
          .where(
            (tag) =>
                tag.toLowerCase().replaceAll('_', '-').split('-').first ==
                requested.split('-').first,
          )
          .toList();
      if (matching.isEmpty) return false;
      final preferred = matching.firstWhere(
        (tag) => tag.toLowerCase().replaceAll('_', '-') == requested,
        orElse: () => matching.firstWhere(
          (tag) => tag.toLowerCase().replaceAll('_', '-').endsWith('-in'),
          orElse: () => matching.first,
        ),
      );
      if (await _tts.setLanguage(preferred) != 1) return false;
      await _tts.awaitSpeakCompletion(true);
      final result = await _tts.speak(text).timeout(const Duration(minutes: 2));
      return result == 1;
    } catch (_) {
      await stop();
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
