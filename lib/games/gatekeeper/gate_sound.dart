import 'package:audioplayers/audioplayers.dart';

import '../../services/game_audio_context.dart';

class GateSound {
  Future<AudioPool?>? _approval;
  Future<AudioPool?>? _denial;
  bool _disposed = false;

  Future<AudioPool?> _make(String filename) async {
    try {
      return await AudioPool.create(
        source: AssetSource('audio/$filename'),
        maxPlayers: 2,
        minPlayers: 1,
        audioContext: GameAudioContext.effects,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> play(bool admitted) async {
    if (_disposed) return;
    try {
      final pool = await (admitted
          ? (_approval ??= _make('gate_allow.wav'))
          : (_denial ??= _make('gate_deny.wav')));
      if (!_disposed && pool != null) await pool.start(volume: 0.58);
    } catch (_) {}
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await (await _approval)?.dispose();
      await (await _denial)?.dispose();
    } catch (_) {}
  }
}
