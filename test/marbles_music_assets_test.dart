import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pausabox/games/marbles/marbles_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Los ocho soundtracks de Canicas están incluidos en el bundle',
      () async {
    const names = <String>[
      'jungle',
      'desert',
      'crystal',
      'moon',
      'lava',
      'ice',
      'ocean',
      'astral',
    ];
    for (final name in names) {
      final bytes =
          await rootBundle.load('assets/audio/marbles/music/$name.mp3');
      expect(bytes.lengthInBytes, greaterThan(100000), reason: name);
      final header = bytes.getUint8(0);
      final next = bytes.getUint8(1);
      expect(
          header == 0x49 || (header == 0xFF && (next & 0xE0) == 0xE0), isTrue,
          reason: 'Encabezado MP3 inválido: $name');
    }
    expect(MarbleArt.biomeBackground.length, 16);
    for (final background in MarbleArt.biomeBackground) {
      expect(background, inInclusiveRange(0, names.length - 1));
    }
  });
}
