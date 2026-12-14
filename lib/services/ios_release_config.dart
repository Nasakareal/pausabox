import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class IosReleaseConfig {
  static bool get isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static const testAds = bool.fromEnvironment('PAUSABOX_IOS_TEST_ADS');
  static const rewardedId = String.fromEnvironment('REWARDED_AD_UNIT_IOS');
  static const interstitialId = String.fromEnvironment('PAUSABOX_INTERSTITIAL_IOS_ID');
  static const privacyUrl = String.fromEnvironment('PAUSABOX_PRIVACY_URL');
  static const termsUrl = String.fromEnvironment('PAUSABOX_TERMS_URL', defaultValue: 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');
  static const productId = String.fromEnvironment('PAUSABOX_IOS_PREMIUM_ID', defaultValue: 'pausabox_premium');
  static const channel = MethodChannel('pausabox/ios');

  static String get rewarded => !kReleaseMode || testAds ? 'ca-app-pub-3940256099942544/1712485313' : rewardedId;
  static String get interstitial => !kReleaseMode || testAds ? 'ca-app-pub-3940256099942544/4411468910' : interstitialId;
  static bool get legalConfigured => validHttps(privacyUrl) && validHttps(termsUrl);
  static bool validHttps(String value) {
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }
  static Future<bool> openLink(String url) async {
    if (!isIOS || !validHttps(url)) return false;
    try {
      return await channel.invokeMethod<bool>('openLink', url) ?? false;
    } catch (_) {
      return false;
    }
  }
}
