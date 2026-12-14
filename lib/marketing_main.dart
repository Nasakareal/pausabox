// Marketing-only entrypoint. This file is never imported by lib/main.dart.
// It opens real production game widgets without initializing advertising.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'games/cat_logic/cat_game_page.dart';
import 'games/cat_logic/cat_level.dart';
import 'games/gatekeeper/gate_game_page.dart';
import 'games/gatekeeper/hospital_game_page.dart';
import 'games/marbles/marbles_game_page.dart';
import 'games/water_sort/bottle_game_page.dart';
import 'games/water_sort/bottle_puzzle.dart';
import 'pausa_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  runApp(const MarketingCaptureApp());
}

class MarketingCaptureApp extends StatelessWidget {
  const MarketingCaptureApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PausaBox Capture',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: PausaColors.background,
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: PausaColors.purple),
    ),
    home: const _CaptureLauncher(),
  );
}

class _CaptureLauncher extends StatelessWidget {
  const _CaptureLauncher();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PausaColors.deeper,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            Image.asset('assets/illustrations/app_icon.png', height: 118),
            const SizedBox(height: 20),
            const Text(
              'PausaBox · Captura',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 28),
            _button(context, 'CANICAS', const MarblesGamePage()),
            _button(
              context,
              'GATOS',
              CatGamePage(
                difficulty: CatDifficulty.easy,
                rewardedAd: _neverShowAd,
              ),
            ),
            _button(
              context,
              'AGUA',
              const BottleGamePage(difficulty: BottleDifficulty.easy),
            ),
            _button(context, 'PORTERÍA', const GateGamePage()),
            _button(context, 'HOSPITAL', const HospitalGamePage()),
            const Spacer(),
          ],
        ),
      ),
    ),
  );

  static Future<bool> _neverShowAd() async => false;

  Widget _button(BuildContext context, String label, Widget page) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FilledButton(
      key: ValueKey('capture_$label'),
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page)),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        backgroundColor: PausaColors.purple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      ),
    ),
  );
}
