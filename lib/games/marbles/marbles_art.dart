import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'marbles_engine.dart';

class MarbleArt {
  MarbleArt(
    this.backgrounds,
    this.balls,
    this.launchers,
    this.rolling,
    this.errors,
  );

  final List<ui.Image?> backgrounds;
  final List<ui.Image?> balls;
  final List<ui.Image?> launchers;
  final List<ui.Image?> rolling;
  static const int rollFrameCount = 16;
  static const int rollFrameSize = 96;
  final List<String> errors;

  static const backgroundNames = <String>[
    'jungle',
    'desert',
    'crystal',
    'moon',
    'volcano',
    'ice',
    'ocean',
    'astral',
  ];
  static const ballNames = <String>[
    'red',
    'cyan',
    'yellow',
    'purple',
    'blue',
    'green',
    'prism',
    'bomb',
    'frost',
  ];
  static const launcherNames = <String>['jungle', 'desert', 'crystal'];
  static const biomeBackground = <int>[
    0,
    6,
    4,
    3,
    1,
    5,
    6,
    3,
    1,
    7,
    4,
    0,
    2,
    4,
    6,
    7,
  ];
  static const biomeLauncher = <int>[
    0,
    2,
    2,
    2,
    1,
    2,
    2,
    0,
    1,
    2,
    0,
    0,
    2,
    1,
    2,
    2,
  ];

  int get loadedCount => [
    ...backgrounds,
    ...balls,
    ...launchers,
    ...rolling,
  ].where((image) => image != null).length;

  static Future<ui.Image> _decode(String location, int width) async {
    final data = await rootBundle.load(location);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  static Future<MarbleArt> load() async {
    const prefix = 'assets/games/marbles/';
    final errors = <String>[];
    Future<ui.Image?> safe(String location, int width) async {
      try {
        return await _decode(location, width);
      } catch (error) {
        errors.add('$location: $error');
        debugPrint('CANICAS V25 ASSET ERROR: $location: $error');
        return null;
      }
    }

    final backgrounds = await Future.wait([
      for (final name in backgroundNames)
        safe('${prefix}backgrounds/$name.jpg', 400),
    ]);
    final balls = await Future.wait([
      for (final name in ballNames) safe('${prefix}sprites/$name.png', 96),
    ]);
    final launchers = await Future.wait([
      for (final name in launcherNames)
        safe('${prefix}sprites/launcher_$name.png', 160),
    ]);
    final rolling = await Future.wait([
      for (final name in ballNames.take(6))
        safe('${prefix}rolling/$name.png', rollFrameCount * rollFrameSize),
    ]);
    return MarbleArt(backgrounds, balls, launchers, rolling, errors);
  }

  ui.Image? backgroundFor(MarbleTrack track) =>
      backgrounds[biomeBackground[track.themeKind % biomeBackground.length]];

  ui.Image? launcherFor(MarbleTrack track) =>
      launchers[biomeLauncher[track.themeKind % biomeLauncher.length]];

  ui.Image? ballFor(int index) => balls[index % 6];

  ui.Image? rollingFor(int index) => rolling[index % 6];

  static int rollingFrame(double radians) {
    final cycles = radians / (2 * 3.141592653589793);
    final normalized = cycles - cycles.floorToDouble();
    return (normalized * rollFrameCount).floor() % rollFrameCount;
  }

  ui.Image? ammoFor(MarbleAmmo ammo) {
    switch (ammo.kind) {
      case MarbleShotKind.normal:
        return ballFor(ammo.color);
      case MarbleShotKind.prism:
        return balls[6];
      case MarbleShotKind.bomb:
        return balls[7];
      case MarbleShotKind.frost:
        return balls[8];
    }
  }

  void dispose() {
    for (final image in [...backgrounds, ...balls, ...launchers, ...rolling]) {
      image?.dispose();
    }
  }
}
