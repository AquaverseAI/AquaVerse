import 'package:flutter_test/flutter_test.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';

void main() {
  test(
    'server operational observations are decoded and encoded without loss',
    () {
      final log = PondLog.fromJson({
        'id': 'fixture-log',
        'pond_id': 'fixture-pond',
        'recorded_at': '2026-12-09T00:00:00Z',
        'feed_given_kg': 12.5,
        'mortality_count': 2,
        'feed_tray': 'some',
        'water_color': 'average',
        'notes': 'observed',
      });
      expect(log.feedGivenKg, 12.5);
      expect(log.mortalityCount, 2);
      expect(log.feedTray, FeedTrayStatus.some);
      expect(log.waterColor, WaterAppearance.average);
      expect(log.notes, 'observed');
      expect(log.toJson()['feed_given_kg'], 12.5);
      expect(log.toJson()['mortality_count'], 2);
    },
  );
}
