import 'package:audioplayers/audioplayers.dart';
import '../../services/game_audio_context.dart';

class CrowdSound {
  final Map<String, Future<AudioPool?>> _pools = {};
  bool _disposed = false;
  Future<AudioPool?> _load(String name) async {
    try {
      final pool = await AudioPool.create(
        source: AssetSource('audio/$name.wav'),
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
    for (final name in [
      'crowd_hit_a',
      'crowd_hit_b',
      'crowd_rally',
      'crowd_victory',
      'crowd_recruit',
      'crowd_perfect',
      'crowd_seal',
    ]) {
      _pools.putIfAbsent(name, () => _load(name));
    }
  }

  Future<void> _play(String name, double volume) async {
    if (_disposed) return;
    final now = DateTime.now();
    try {
      final pool = await _pools.putIfAbsent(name, () => _load(name));
      if (!_disposed &&
          pool != null &&
          DateTime.now().difference(now).inMilliseconds < 250) {
        await pool.start(volume: volume);
      }
    } catch (_) {}
  }

  Future<void> recruit() => _play('crowd_recruit', .35);
  Future<void> seal() => _play('crowd_seal', .42);
  Future<void> perfect() => _play('crowd_perfect', .46);
  Future<void> hit(int n) =>
      _play(n.isEven ? 'crowd_hit_a' : 'crowd_hit_b', .43);
  Future<void> rally() => _play('crowd_rally', .58);
  Future<void> victory() => _play('crowd_victory', .55);
  Future<void> dispose() async {
    _disposed = true;
    for (final future in _pools.values) {
      try {
        await (await future)?.dispose();
      } catch (_) {}
    }
    _pools.clear();
  }
}
