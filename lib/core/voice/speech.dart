import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Reading aloud with the phone's own voices. A language whose voice is not
/// installed may still be spoken by the phone's online voice.
class SpeechOutput extends Notifier<String?> {
  FlutterTts? _tts;
  Completer<bool>? _reading;

  /// The text being read, or null.
  @override
  String? build() {
    ref.onDispose(() {
      _tts?.stop();
      _finish(true, disposed: true);
    });
    return null;
  }

  void _finish(bool spoken, {bool disposed = false}) {
    if (!disposed) state = null;
    final reading = _reading;
    _reading = null;
    reading?.complete(spoken);
  }

  /// Ends when the reading does. False when the phone has no voice for
  /// [language], or only an online one that could not be reached.
  Future<bool> speak(String text, String language) async {
    final tts = _tts ??= FlutterTts()
      ..setCompletionHandler(() => _finish(true))
      ..setCancelHandler(() => _finish(true))
      ..setErrorHandler((_) => _finish(false));
    _finish(true);
    try {
      final locale = '$language-IN';
      if (await tts.isLanguageAvailable(locale) != true) return false;
      await tts.setLanguage(locale);
      await tts.setSpeechRate(0.45);
      state = text;
      final reading = _reading = Completer<bool>();
      if (await tts.speak(text) == 1) return await reading.future;
    } on PlatformException {
      // No speech engine is installed.
    } on MissingPluginException {
      // This platform has no speech plugin.
    }
    _finish(false);
    return false;
  }

  Future<void> stop() async {
    _finish(true);
    await _tts?.stop();
  }
}

final speechOutputProvider = NotifierProvider<SpeechOutput, String?>(SpeechOutput.new);

enum ListenStart { listening, refused, unsupported }

/// Dictation with the phone's recognizer. Audio is handled by that service and
/// never stored or sent by this app.
class SpeechInput {
  final _recognizer = SpeechToText();

  /// Asks for the microphone the first time.
  Future<ListenStart> listen({
    required String language,
    required void Function(String words, bool isFinal) onWords,
    required void Function() onDone,
  }) async {
    var ended = false;
    void end() {
      if (ended) return;
      ended = true;
      onDone();
    }

    try {
      final ready = await _recognizer.initialize(
        onStatus: (status) {
          if (status == SpeechToText.doneStatus) end();
        },
        onError: (_) => end(),
      );
      if (!ready) {
        return await _recognizer.hasPermission ? ListenStart.unsupported : ListenStart.refused;
      }
      final locale = (await _recognizer.locales())
          .where((l) => l.localeId.toLowerCase().startsWith(language))
          .firstOrNull;
      if (locale == null) return ListenStart.unsupported;
      await _recognizer.listen(
        onResult: (r) => onWords(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(
          localeId: locale.localeId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
        ),
      );
      return ListenStart.listening;
    } on PlatformException {
      return ListenStart.unsupported;
    } on MissingPluginException {
      return ListenStart.unsupported;
    }
  }

  Future<void> stop() => _recognizer.stop();
}

final speechInputProvider = Provider<SpeechInput>((_) => SpeechInput());
