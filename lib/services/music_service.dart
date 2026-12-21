import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game_audio_context.dart';

class MusicService {
  MusicService._() {
    _completion = _player.onPlayerComplete.listen((_) {
      if (enabled.value && _appVisible) {
        _next();
      }
    });
  }

  static final MusicService instance = MusicService._();
  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  final List<String> _tracks = [];
  StreamSubscription<void>? _completion;
  int _index = 0;
  bool _ready = false;
  Future<void>? _restoration;
  bool _appVisible = true;

  Future<void> onAppLifecycleChanged(AppLifecycleState state) async {
    _appVisible = state == AppLifecycleState.resumed;
    if (!_appVisible) {
      await _player.pause();
    } else if (enabled.value && _ready && _tracks.isNotEmpty) {
      await _player.resume();
    }
  }

  Future<bool> _loadTracks() async {
    if (_ready) return _tracks.isNotEmpty;
    _ready = true;
    for (final file in ['track_01.mp3', 'track_02.mp3']) {
      try {
        await rootBundle.load('assets/audio/$file');
        _tracks.add('audio/$file');
      } catch (_) {}
    }
    await _player.setAudioContext(GameAudioContext.music);
    await _player.setVolume(0.35);
    await _player.setReleaseMode(ReleaseMode.stop);
    return _tracks.isNotEmpty;
  }

  Future<void> restore() => _restoration ??= _restoreSaved();

  Future<void> _restoreSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('pb_music_enabled') != true) return;
      if (!await _loadTracks()) return;
      enabled.value = true;
      if (_appVisible) {
        await _player.play(
          AssetSource(_tracks[_index]),
          ctx: GameAudioContext.music,
        );
      }
    } catch (_) {
      enabled.value = false;
    }
  }

  Future<bool> toggle() async {
    await restore();
    if (enabled.value) {
      enabled.value = false;
      await _player.pause();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pb_music_enabled', false);
      return true;
    }
    if (!await _loadTracks()) return false;
    enabled.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pb_music_enabled', true);
    try {
      if (_appVisible) {
        await _player.play(
          AssetSource(_tracks[_index]),
          ctx: GameAudioContext.music,
        );
      }
    } catch (_) {
      enabled.value = false;
      return false;
    }
    return true;
  }

  Future<void> _next() async {
    if (!enabled.value || !_appVisible || _tracks.isEmpty) return;
    _index = (_index + 1) % _tracks.length;
    try {
      await _player.play(
        AssetSource(_tracks[_index]),
        ctx: GameAudioContext.music,
      );
    } catch (_) {
      enabled.value = false;
    }
  }

  void dispose() {
    _completion?.cancel();
    enabled.dispose();
    _player.dispose();
  }
}
