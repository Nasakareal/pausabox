import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/services/ios_release_config.dart';

void main() {
  test('Las URLs legales deben ser HTTPS y tener host', () {
    expect(IosReleaseConfig.validHttps('https://pausabox.example/privacy'), isTrue);
    expect(IosReleaseConfig.validHttps('http://pausabox.example/privacy'), isFalse);
    expect(IosReleaseConfig.validHttps('https:///privacy'), isFalse);
    expect(IosReleaseConfig.validHttps(''), isFalse);
  });

  test('Los bloques de prueba de iOS respetan su formato', () {
    expect(IosReleaseConfig.rewarded, 'ca-app-pub-3940256099942544/1712485313');
    expect(IosReleaseConfig.interstitial, 'ca-app-pub-3940256099942544/4411468910');
  });
}
