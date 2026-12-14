import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/services/product_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cuenta aperturas por juego sin guardar datos personales', () async {
    SharedPreferences.setMockInitialValues({});
    final analytics = ProductAnalytics.instance;

    await analytics.track('game_open', game: 'canicas');
    await analytics.track('game_open', game: 'canicas');
    await analytics.track('game_open', game: 'gatos');
    await analytics.track('rewarded_completed', game: 'canicas');

    final snapshot = await analytics.localSnapshot();
    expect(snapshot['games'], containsPair('canicas', 2));
    expect(snapshot['games'], containsPair('gatos', 1));
    expect(snapshot['events'], containsPair('game_open', 3));
    expect(snapshot['events'], containsPair('rewarded_completed', 1));
    expect(snapshot, isNot(contains('email')));
    expect(snapshot, isNot(contains('advertisingId')));
  });
}
