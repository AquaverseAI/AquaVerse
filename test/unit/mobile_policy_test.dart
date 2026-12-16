import 'package:flutter_test/flutter_test.dart';
import 'package:aquaverse_farmer_app/core/config/mobile_policy.dart';

void main() {
  test('remote policy only accepts HTTPS URLs and valid build number', () {
    final policy = MobilePolicy.fromJson({
      'maintenance': false,
      'minimum_build': 3,
      'update_url': 'https://example.invalid/app',
      'privacy_url': 'http://example.invalid/privacy',
      'terms_url': 'https://user:secret@example.invalid/terms',
    });
    expect(policy.minimumBuild, 3);
    expect(policy.update, isNotNull);
    expect(policy.privacy, isNull);
    expect(policy.terms, isNull);
    expect(
      () => MobilePolicy.fromJson({'maintenance': false, 'minimum_build': 0}),
      throwsFormatException,
    );
  });
}
