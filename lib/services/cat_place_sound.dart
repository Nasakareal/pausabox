import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'game_audio_context.dart';

class CatPlaceSound {
  Future<AudioPool?>? _pool;
  bool _disposed = false;

  Future<AudioPool?> _initialize() async {
    try {
      await rootBundle.load('assets/audio/meowdoku/cat_place.wav');
      return await AudioPool.create(
        source: AssetSource('audio/meowdoku/cat_place.wav'),
        maxPlayers: 2,
        minPlayers: 1,
        audioContext: GameAudioContext.effects,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> play() async {
    if (_disposed) return;
    try {
      final pool = await (_pool ??= _initialize());
      if (!_disposed && pool != null) await pool.start(volume: 0.56);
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
