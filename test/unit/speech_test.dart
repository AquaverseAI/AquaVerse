import 'package:aquaverse_farmer_app/core/voice/speech.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  final messenger = binding.defaultBinaryMessenger;
  late ProviderContainer app;
  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'isLanguageAvailable' ? true : 1;
    });
    app = ProviderContainer();
  });
  tearDown(() {
    app.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> fromPhone(String method, [Object? argument]) => messenger.handlePlatformMessage(
    'flutter_tts',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, argument)),
    (_) {},
  );

  test('a reading that finishes was spoken, in the language asked for', () async {
    final reading = app.read(speechOutputProvider.notifier).speak('नमस्ते', 'hi');
    await pumpEventQueue();
    expect(app.read(speechOutputProvider), 'नमस्ते');
    expect(calls.firstWhere((c) => c.method == 'setLanguage').arguments, 'hi-IN');
    await fromPhone('speak.onComplete');
    expect(await reading, isTrue);
    expect(app.read(speechOutputProvider), isNull);
  });

  test('an online voice that cannot be reached is not silent', () async {
    final reading = app.read(speechOutputProvider.notifier).speak('नमस्ते', 'hi');
    await pumpEventQueue();
    await fromPhone('speak.onError', 'Error from TextToSpeech (speak) - -6');
    expect(await reading, isFalse);
    expect(app.read(speechOutputProvider), isNull);
  });

  test('stopping, or starting another, ends the first without a complaint', () async {
    final speech = app.read(speechOutputProvider.notifier);
    final first = speech.speak('one', 'en');
    await pumpEventQueue();
    final second = speech.speak('two', 'en');
    expect(await first, isTrue);
    await pumpEventQueue();
    expect(app.read(speechOutputProvider), 'two');
    await speech.stop();
    expect(await second, isTrue);
  });
}
