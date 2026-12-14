import 'dart:ui';

import 'marbles_classic_catalog.dart';

class MarbleBiome {
  const MarbleBiome(this.name, this.accent, this.highlight, this.background);
  final String name;
  final Color accent;
  final Color highlight;
  final Color background;
}

const List<MarbleBiome> marbleBiomes = [
  MarbleBiome(
    'SELVA DE JADE',
    Color(0xFF80DA91),
    Color(0xFFE5F4B0),
    Color(0xFF112D28),
  ),
  MarbleBiome(
    'LAGUNA CELESTE',
    Color(0xFF61CBE5),
    Color(0xFFB4F0FF),
    Color(0xFF102D44),
  ),
  MarbleBiome(
    'TEMPLO DE LAVA',
    Color(0xFFFF926B),
    Color(0xFFFFD794),
    Color(0xFF3B2024),
  ),
  MarbleBiome(
    'PALACIO AMATISTA',
    Color(0xFFC2A3FF),
    Color(0xFFF6C8FF),
    Color(0xFF2B2145),
  ),
  MarbleBiome(
    'DUNAS DORADAS',
    Color(0xFFFFC76E),
    Color(0xFFFFE4A2),
    Color(0xFF382B28),
  ),
  MarbleBiome(
    'GLACIAR ANTIGUO',
    Color(0xFF80D8FF),
    Color(0xFFDAFFFF),
    Color(0xFF182F49),
  ),
  MarbleBiome(
    'ABISMO CORALINO',
    Color(0xFFFF83A5),
    Color(0xFF84F3E4),
    Color(0xFF1A3043),
  ),
  MarbleBiome(
    'REINO DE LAS BRUMAS',
    Color(0xFF87D8D0),
    Color(0xFFE0FFC6),
    Color(0xFF263940),
  ),
  MarbleBiome(
    'CIUDAD MECANICA',
    Color(0xFFD1A767),
    Color(0xFFFAE7B1),
    Color(0xFF292C37),
  ),
  MarbleBiome(
    'JARDIN ESTELAR',
    Color(0xFFACACFF),
    Color(0xFFFFD7F8),
    Color(0xFF1A2044),
  ),
  MarbleBiome(
    'SANTUARIO RUBI',
    Color(0xFFFF7692),
    Color(0xFFFFDDAA),
    Color(0xFF3A2332),
  ),
  MarbleBiome(
    'BOSQUE ESMERALDA',
    Color(0xFF6DD6A7),
    Color(0xFFD3F5A4),
    Color(0xFF153B34),
  ),
  MarbleBiome(
    'CRISTAL DEL ALBA',
    Color(0xFF92CAFF),
    Color(0xFFFFE7AA),
    Color(0xFF242B47),
  ),
  MarbleBiome(
    'OBSIDIANA',
    Color(0xFFEEA2A0),
    Color(0xFFE8D4FF),
    Color(0xFF292431),
  ),
  MarbleBiome(
    'BAHIA DE PERLAS',
    Color(0xFF69DAD0),
    Color(0xFFFFE8D3),
    Color(0xFF133C43),
  ),
  MarbleBiome(
    'ECOS DEL COSMOS',
    Color(0xFFC49BFF),
    Color(0xFF9CEEF8),
    Color(0xFF202447),
  ),
];

bool isMarblesDifficultLevel(int level) => level >= 6 && (level - 6) % 7 == 0;

Path _buildClassicPath(List<double> coordinates, bool flipX, bool flipY) {
  double x(double value) => flipX ? 400 - value : value;
  double y(double value) => flipY ? 640 - value : value;
  final path = Path()..moveTo(x(coordinates[0]), y(coordinates[1]));
  for (var i = 2; i < coordinates.length; i += 6) {
    path.cubicTo(
      x(coordinates[i]),
      y(coordinates[i + 1]),
      x(coordinates[i + 2]),
      y(coordinates[i + 3]),
      x(coordinates[i + 4]),
      y(coordinates[i + 5]),
    );
  }
  return path;
}

class MarbleTrack {
  MarbleTrack({this.level = 1, this.lane = 0}) {
    if (level < 1) throw ArgumentError.value(level, 'level');
    if (lane < 0 || lane > 1) throw ArgumentError.value(lane, 'lane');
    difficult = isMarblesDifficultLevel(level);
    if (lane == 1 && !difficult) {
      throw ArgumentError('El segundo camino solo existe en niveles difíciles');
    }
    final doubleCount = level < 6 ? 0 : (level - 6) ~/ 7 + 1;
    final catalog = difficult ? classicDoubleMaps : classicSingleMaps;
    final index = difficult ? doubleCount - 1 : level - 1 - doubleCount;
    final chapter = index ~/ catalog.length;
    final template = catalog[index % catalog.length];
    themeKind = (level - 1) % marbleBiomes.length;
    final biome = marbleBiomes[themeKind];
    scenicSeed = level * 7829 + chapter * 53;
    title = difficult ? 'DOS SERPIENTES' : biome.name;
    subtitle = difficult
        ? '${template.name} · DESAFÍO DOBLE'
        : '${template.name} · TEMPLO ${chapter + 1}';
    accent = biome.accent;
    highlight = biome.highlight;
    background = biome.background;
    launcher = const Offset(200, 320);
    final flipX = chapter.isOdd;
    final flipY = (chapter ~/ 2).isOdd;
    path = _buildClassicPath(template.paths[lane], flipX, flipY);
    _metric = path.computeMetrics().first;
  }

  final int lane;
  final int level;
  late final bool difficult;
  late final int themeKind;
  late final int scenicSeed;
  late final Path path;
  late final PathMetric _metric;
  late final String title;
  late final String subtitle;
  late final Color accent;
  late final Color highlight;
  late final Color background;
  late final Offset launcher;
  double get length => _metric.length;

  Offset position(double distance) =>
      _metric
          .getTangentForOffset(distance.clamp(0.0, length).toDouble())
          ?.position ??
      launcher;

  Offset direction(double distance) =>
      _metric
          .getTangentForOffset(distance.clamp(0.0, length).toDouble())
          ?.vector ??
      const Offset(1, 0);
}
