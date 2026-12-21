import 'dart:async';
import 'package:flutter/material.dart';
import 'services/music_service.dart';
import 'services/rewarded_ads.dart';
import 'services/inactivity_reminder_service.dart';
import 'services/premium_service.dart';
import 'room/room_page.dart';
import 'pausa_theme.dart';
import 'services/product_analytics.dart';
import 'services/ios_release_config.dart';
import 'services/ios_ad_consent.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(PremiumService.instance.initialize());
  unawaited(MusicService.instance.restore());
  unawaited(RewardedAds.instance.preload());
  unawaited(RewardedAds.instance.preloadLegionInterstitial());
  unawaited(ProductAnalytics.instance.initialize());
  runApp(const PausaBoxApp());
}

class PausaBoxApp extends StatefulWidget {
  const PausaBoxApp({super.key});

  @override
  State<PausaBoxApp> createState() => _PausaBoxAppState();
}

class _PausaBoxAppState extends State<PausaBoxApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (IosReleaseConfig.isIOS) {
      unawaited(_startIosReminder());
    } else {
      unawaited(InactivityReminderService.instance.refresh());
    }
  }

  Future<void> _startIosReminder() async {
    await IosAdConsent.prepare();
    if (mounted) await InactivityReminderService.instance.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(MusicService.instance.onAppLifecycleChanged(state));
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (!IosReleaseConfig.isIOS) {
        unawaited(InactivityReminderService.instance.refresh());
      } else if (state == AppLifecycleState.resumed) {
        unawaited(_startIosReminder());
      }
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(PremiumService.instance.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PausaBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: PausaColors.background,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: PausaColors.purple,
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: PausaColors.ink,
          displayColor: PausaColors.ink,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: PausaColors.background,
          foregroundColor: PausaColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: PausaColors.purple,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      home: const RoomPage(),
    );
  }
}
