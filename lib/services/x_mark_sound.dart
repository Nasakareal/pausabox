import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'game_audio_context.dart';

class XMarkSound {
  Future<AudioPool?>? _pool;
  DateTime? _lastPlayed;
  bool _disposed = false;

  Future<AudioPool?> _initialize() async {
    try {
      await rootBundle.load('assets/audio/meowdoku/track_01.wav');
      return await AudioPool.create(
        source: AssetSource('audio/meowdoku/track_01.wav'),
        maxPlayers: 3,
        minPlayers: 1,
        audioContext: GameAudioContext.effects,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> play() async {
    if (_disposed) return;
    final now = DateTime.now();
    if (_lastPlayed != null &&
        now.difference(_lastPlayed!).inMilliseconds < 95) {
      return;
    }
    _lastPlayed = now;
    try {
      final pool = await (_pool ??= _initialize());
      if (!_disposed && pool != null) {
        await pool.start(volume: 0.55);
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      final pool = await _pool;
      await pool?.dispose();
    } catch (_) {}
  }
}
