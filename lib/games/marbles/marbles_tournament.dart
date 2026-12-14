import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

class MarbleTournamentEntry {
  const MarbleTournamentEntry({
    required this.name,
    required this.points,
    required this.isPlayer,
    required this.position,
  });

  final String name;
  final int points;
  final bool isPlayer;
  final int position;
}

class MarbleTournamentResult {
  const MarbleTournamentResult({
    required this.cup,
    required this.round,
    required this.completedRounds,
    required this.earnedPoints,
    required this.totalPoints,
    required this.rank,
    required this.previousRank,
    required this.standings,
    this.nextCup,
  });

  final String cup;
  final int round;
  final int completedRounds;
  final int earnedPoints;
  final int totalPoints;
  final int rank;
  final int previousRank;
  final List<MarbleTournamentEntry> standings;
  final String? nextCup;

  bool get promoted => nextCup != null;
  int get positionsGained => math.max(0, previousRank - rank);
}

class MarblesTournament {
  static const int roundsPerCup = 8;
  static const String _scorePrefix = 'pb_canicas_copa_v1_nivel_';
  static const String _unlockedKey = 'pb_canicas_v1_unlocked';
  static const List<String> _cupNames = [
    'COPA BRONCE',
    'COPA PLATA',
    'COPA ORO',
    'COPA PLATINO',
    'COPA DIAMANTE',
    'COPA MAESTROS',
    'COPA ESTELAR',
    'COPA LEYENDAS',
  ];
  static const List<String> _rivals = [
    'LunaPixel',
    'AstroNova',
    'Lince Cósmico',
    'Sombra Azul',
    'Capitán Ámbar',
  ];
  static const List<int> _rivalBase = [150, 230, 310, 395, 470];
  static const List<int> _rivalGrowth = [150, 154, 160, 168, 175];

  static String cupName(int cupIndex) {
    if (cupIndex < _cupNames.length) return _cupNames[cupIndex];
    return 'COPA INFINITA ${cupIndex - _cupNames.length + 1}';
  }

  static int pointsForScore(int score) =>
      205 + math.min(110, math.max(0, score) ~/ 125);

  static String _key(int level) => '$_scorePrefix$level';

  static List<MarbleTournamentEntry> _standings(
    int cupIndex,
    int played,
    int playerPoints,
  ) {
    final entries = <MarbleTournamentEntry>[
      const MarbleTournamentEntry(
        name: 'TÚ',
        points: 0,
        isPlayer: true,
        position: 0,
      ),
    ];
    for (var i = 0; i < _rivals.length; i++) {
      final rotation = (i + cupIndex) % _rivals.length;
      final points =
          _rivalBase[i] +
          _rivalGrowth[i] * played +
          (cupIndex * 17 + i * 11 + played * 7) % 23;
      entries.add(
        MarbleTournamentEntry(
          name: _rivals[rotation],
          points: points,
          isPlayer: false,
          position: 0,
        ),
      );
    }
    entries[0] = MarbleTournamentEntry(
      name: 'TÚ',
      points: playerPoints,
      isPlayer: true,
      position: 0,
    );
    entries.sort((a, b) {
      final order = b.points.compareTo(a.points);
      if (order != 0) return order;
      return a.isPlayer
          ? -1
          : b.isPlayer
          ? 1
          : a.name.compareTo(b.name);
    });
    return List.unmodifiable(
      List.generate(entries.length, (index) {
        final entry = entries[index];
        return MarbleTournamentEntry(
          name: entry.name,
          points: entry.points,
          isPlayer: entry.isPlayer,
          position: index + 1,
        );
      }),
    );
  }

  static Future<MarbleTournamentResult> recordWin(int level, int score) async {
    final preferences = await SharedPreferences.getInstance();
    final unlocked = preferences.getInt(_unlockedKey) ?? 1;
    final cupIndex = (level - 1) ~/ roundsPerCup;
    final cupStart = cupIndex * roundsPerCup + 1;
    final round = level - cupStart + 1;
    final gained = pointsForScore(score);
    var previousPoints = 0;
    var updatedPoints = 0;
    var previouslyPlayed = 0;
    var completed = 0;
    var savedPoints = 0;

    for (
      var currentLevel = cupStart;
      currentLevel < cupStart + roundsPerCup;
      currentLevel++
    ) {
      final current =
          preferences.getInt(_key(currentLevel)) ??
          (currentLevel < unlocked ? 205 : 0);
      final improved = currentLevel == level
          ? math.max(current, gained)
          : current;
      if (currentLevel == level) savedPoints = improved;
      previousPoints += current;
      updatedPoints += improved;
      if (current > 0) previouslyPlayed++;
      if (improved > 0) completed++;
    }

    await preferences.setInt(_key(level), savedPoints);
    final before = _standings(cupIndex, previouslyPlayed, previousPoints);
    final after = _standings(cupIndex, completed, updatedPoints);
    final beforeRank = before.firstWhere((entry) => entry.isPlayer).position;
    final rank = after.firstWhere((entry) => entry.isPlayer).position;

    return MarbleTournamentResult(
      cup: cupName(cupIndex),
      round: round,
      completedRounds: completed,
      earnedPoints: updatedPoints - previousPoints,
      totalPoints: updatedPoints,
      rank: rank,
      previousRank: beforeRank,
      standings: after,
      nextCup: round == roundsPerCup && completed == roundsPerCup
          ? cupName(cupIndex + 1)
          : null,
    );
  }
}
