import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import '../../services/game_audio_context.dart';

class OceanSound {
  final Map<String, Future<AudioPool?>> _pools = {};
  bool _disposed = false;

  Future<AudioPool?> _load(String name) async {
    try {
      final pool = await AudioPool.create(
        source: AssetSource('audio/ocean_$name.wav'),
        minPlayers: 1,
        maxPlayers: 2,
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
    for (final name in ['eat', 'hit', 'pearl', 'win']) {
      _pools.putIfAbsent(name, () => _load(name));
    }
  }

  Future<void> play(String name, {double volume = .35}) async {
    if (_disposed) return;
    final started = DateTime.now();
    try {
      final pool = await _pools.putIfAbsent(name, () => _load(name));
      if (!_disposed &&
          pool != null &&
          DateTime.now().difference(started).inMilliseconds < 250) {
        await pool.start(volume: volume);
      }
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    for (final future in _pools.values) {
      unawaited(
        future.then((pool) async {
          try {
            await pool?.dispose();
          } catch (_) {}
        }),
      );
    }
    _pools.clear();
  }
}
