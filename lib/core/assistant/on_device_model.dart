import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum OnDeviceModelStatus { available, downloadable, downloading, unavailable }

/// Gemini Nano through ML Kit GenAI (see OnDeviceModel.kt). Few phones have it,
/// so everything that uses it must also work without it.
class OnDeviceModel {
  const OnDeviceModel();

  static const _channel = MethodChannel('aquaverse/on_device_model');

  Future<OnDeviceModelStatus> status() async {
    try {
      final name = await _channel.invokeMethod<String>('status');
      return OnDeviceModelStatus.values.asNameMap()[name] ?? OnDeviceModelStatus.unavailable;
    } on PlatformException {
      return OnDeviceModelStatus.unavailable;
    } on MissingPluginException {
      return OnDeviceModelStatus.unavailable;
    }
  }

  /// Completes when the model is ready. Throws [PlatformException] on failure.
  Future<void> download() => _channel.invokeMethod<void>('download');

  /// Null when the model could not answer.
  Future<String?> generate(String prompt) async {
    try {
      return await _channel
          .invokeMethod<String>('generate', {'prompt': prompt})
          .timeout(const Duration(seconds: 25));
    } on Exception {
      return null;
    }
  }
}

final onDeviceModelProvider = Provider<OnDeviceModel>((_) => const OnDeviceModel());

final onDeviceModelStatusProvider = FutureProvider.autoDispose<OnDeviceModelStatus>(
  (ref) => ref.watch(onDeviceModelProvider).status(),
);
