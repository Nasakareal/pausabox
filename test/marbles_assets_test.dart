import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_art.dart';
import 'package:pausabox/games/marbles/marbles_game_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('el modulo completo del juego compila', () {
    expect(const MarblesGamePage(), isNotNull);
  });

  test('los 26 recursos están empaquetados y se decodifican', () async {
    const root = 'assets/games/marbles/';
    for (final name in MarbleArt.backgroundNames) {
      final bytes = await rootBundle.load('${root}backgrounds/$name.jpg');
      expect(bytes.lengthInBytes, greaterThan(10000), reason: name);
    }
    for (final name in MarbleArt.ballNames) {
      final bytes = await rootBundle.load('${root}sprites/$name.png');
      expect(bytes.lengthInBytes, greaterThan(10000), reason: name);
    }
    for (final name in MarbleArt.launcherNames) {
      final bytes = await rootBundle.load('${root}sprites/launcher_$name.png');
      expect(bytes.lengthInBytes, greaterThan(10000), reason: name);
    }
    for (final name in MarbleArt.ballNames.take(6)) {
      final bytes = await rootBundle.load('${root}rolling/$name.png');
      expect(bytes.lengthInBytes, greaterThan(100000), reason: name);
    }
    final art = await MarbleArt.load();
    expect(art.errors, isEmpty, reason: art.errors.join('\n'));
    expect(art.loadedCount, 26);
    expect(MarbleArt.rollingFrame(0), 0);
    expect(MarbleArt.rollingFrame(6.283185307179586), 0);
    expect(MarbleArt.rollingFrame(-0.01), 15);
    for (final sprite in art.rolling) {
      expect(sprite!.width, MarbleArt.rollFrameCount * MarbleArt.rollFrameSize);
      expect(sprite.height, MarbleArt.rollFrameSize);
    }
    art.dispose();
  });
}
