import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:aquaverse_farmer_app/core/services/bhashini_tts_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native voice engine reports locales and completes speech when available',
    (tester) async {
      final tts = FlutterTts();
      final tags = await tts.getLanguages;
      final locales = tags is List
          ? tags.whereType<String>().toList()
          : <String>[];
      final service = BhashiniTtsService();
      for (final entry in {
        'en': 'AquaVerse voice test',
        'ta': 'வணக்கம்',
      }.entries) {
        final available = locales.any(
          (t) => t.toLowerCase().split(RegExp('[-_]')).first == entry.key,
        );
        final completed = await service.speakText(
          text: entry.value,
          langCode: entry.key,
        );
        // Report native completion honestly. No claim of audible playback.
        // An unavailable locale must not report success.
        debugPrint(
          'VOICE_RESULT ${entry.key} available=$available completed=$completed',
        );
        if (!available) expect(completed, false);
      }
      await service.stop();
    },
  );
}
