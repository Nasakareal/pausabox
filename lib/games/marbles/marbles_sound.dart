import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../../services/game_audio_context.dart';
import 'marbles_engine.dart';

class MarblesSound {
  static const Map<MarbleCue, String> _files = {
    MarbleCue.shoot: 'shoot.wav',
    MarbleCue.insert: 'insert.wav',
    MarbleCue.pop: 'pop.wav',
    MarbleCue.combo: 'combo.wav',
    MarbleCue.bomb: 'bomb.wav',
    MarbleCue.frost: 'frost.wav',
    MarbleCue.swap: 'swap.wav',
    MarbleCue.retract: 'retract.wav',
    MarbleCue.rejoin: 'rejoin.wav',
    MarbleCue.victory: 'victory.wav',
    MarbleCue.defeat: 'defeat.wav',
    MarbleCue.warning: 'warning.wav',
    MarbleCue.difficult: 'difficult.wav',
  };
  final Map<MarbleCue, Future<AudioPool?>> _pools = {};
  bool _disposed = false;

  Future<AudioPool?> _load(MarbleCue cue) async {
    try {
      final file = _files[cue]!;
      await rootBundle.load('assets/audio/marbles/$file');
      final pool = await AudioPool.create(
        source: AssetSource('audio/marbles/$file'),
        minPlayers: 1,
        maxPlayers: cue == MarbleCue.pop || cue == MarbleCue.shoot ? 4 : 2,
        audioContext: GameAudioContext.effects,
      );
      if (_disposed) {
        await pool.dispose();
        return null;
      }
      return pool;
    } catch (_) {
      return null;
    }
  }

  void warmUp() {
    for (final cue in MarbleCue.values) {
      _pools.putIfAbsent(cue, () => _load(cue));
    }
  }

  Future<void> play(MarbleCue cue) async {
    if (_disposed) return;
    try {
      final pool = await _pools.putIfAbsent(cue, () => _load(cue));
      if (_disposed || pool == null) return;
      await pool.start(
        volume: switch (cue) {
          MarbleCue.warning => 0.37,
          MarbleCue.difficult => 0.62,
          MarbleCue.shoot => 0.49,
          MarbleCue.swap => 0.43,
          MarbleCue.retract => 0.48,
          MarbleCue.rejoin => 0.52,
          _ => 0.65,
        },
      );
    } catch (_) {}
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final entry in _pools.values) {
      try {
        final pool = await entry;
        await pool?.dispose();
      } catch (_) {}
    }
    _pools.clear();
  }
}
