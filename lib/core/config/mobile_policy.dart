import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'environment_config.dart';
import '../network/interceptors/remote_test_interceptor.dart';

class MobilePolicy {
  final bool maintenance;
  final int minimumBuild;
  final Uri? update, privacy, terms, deletion;
  const MobilePolicy({
    required this.maintenance,
    required this.minimumBuild,
    this.update,
    this.privacy,
    this.terms,
    this.deletion,
  });

  static Uri? safeLink(dynamic value) {
    if (value is! String) return null;
    final uri = Uri.tryParse(value);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  factory MobilePolicy.fromJson(Map<String, dynamic> value) {
    final build = value['minimum_build'];
    if (build is! int || build < 1 || value['maintenance'] is! bool) {
      throw const FormatException('Invalid mobile policy');
    }
    return MobilePolicy(
      maintenance: value['maintenance'] as bool,
      minimumBuild: build,
      update: safeLink(value['update_url']),
      privacy: safeLink(value['privacy_url']),
      terms: safeLink(value['terms_url']),
      deletion: safeLink(value['deletion_url']),
    );
  }
}

// Public, credential-free configuration fetch. Do not block offline access when
// configuration is unavailable; this is a client advisory gate, not API access control.
final mobilePolicyProvider = FutureProvider<MobilePolicy>((ref) async {
  final dio = Dio(
    BaseOptions(
      baseUrl: EnvironmentConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      followRedirects: false,
    ),
  );
  attachRemoteTestAccess(dio);
  ref.onDispose(() => dio.close(force: true));
  final response = await dio.get<Map<String, dynamic>>('/v1/mobile/config');
  return MobilePolicy.fromJson(response.data!);
});
