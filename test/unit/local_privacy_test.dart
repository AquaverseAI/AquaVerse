import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aquaverse_farmer_app/core/storage/onboarding_flag_store.dart';
import 'package:aquaverse_farmer_app/core/network/network_failure.dart';
import 'package:dio/dio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy plaintext phone removed and never stored again', () async {
    SharedPreferences.setMockInitialValues({
      'user_mobile_number': 'fixture',
      'has_onboarded': true,
    });
    final flags = await OnboardingFlagStore.create();
    final prefs = await SharedPreferences.getInstance();
    expect(flags.hasOnboarded, isTrue);
    expect(prefs.containsKey('user_mobile_number'), isFalse);
    await flags.setMobileNumber('fixture');
    expect(prefs.containsKey('user_mobile_number'), isFalse);
  });
  test('401 and server errors never qualify for offline cache fallback', () {
    final options = RequestOptions(path: '/v1/alerts');
    for (final code in [401, 403, 500, 503]) {
      expect(
        isTransportFailure(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(requestOptions: options, statusCode: code),
          ),
        ),
        isFalse,
      );
    }
    expect(
      isTransportFailure(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        ),
      ),
      isTrue,
    );
    expect(
      isTransportFailure(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badCertificate,
        ),
      ),
      isFalse,
    );
  });
}
