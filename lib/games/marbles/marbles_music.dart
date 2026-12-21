import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/game_audio_context.dart';

class MarblesMusic {
  static const _prefKey = 'pausabox_canicas_music_enabled_v28';
  static const _themes = <String>[
    'jungle.mp3',
    'desert.mp3',
    'crystal.mp3',
    'moon.mp3',
    'lava.mp3',
    'ice.mp3',
    'ocean.mp3',
    'astral.mp3',
  ];
  static const double _musicVolume = 0.28;

  final AudioPlayer _player = AudioPlayer();
  late final Future<void> _ready = _initialize();
  Future<void> _operations = Future<void>.value();
  bool _enabled = true;
  bool _playing = false;
  bool _disposed = false;
  bool _appVisible = true;
  int? _backgroundIndex;
  String? _loadedFile;

  void onAppLifecycleChanged(AppLifecycleState state) {
    _appVisible = state == AppLifecycleState.resumed;
    _enqueue(_apply);
  }

  bool get enabled => _enabled;
  Future<void> get ready => _ready;

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_disposed) _enabled = prefs.getBool(_prefKey) ?? true;
    } catch (error) {
      debugPrint('CANICAS MUSIC: preferencias: $error');
    }
    if (_disposed) return;
    try {
      await _player.setAudioContext(GameAudioContext.effects);
      await _player.setReleaseMode(ReleaseMode.loop);
    } catch (error) {
      debugPrint('CANICAS MUSIC: contexto: $error');
    }
  }

  void _enqueue(Future<void> Function() job) {
    _operations = _operations
        .then((_) async {
          await _ready;
          if (_disposed) return;
          await job();
        })
        .catchError((Object error) {
          debugPrint('CANICAS MUSIC: reproducción: $error');
        });
  }

  void setScene(int backgroundIndex, {required bool playing}) {
    if (_disposed) return;
    final index = backgroundIndex % _themes.length;
    if (_backgroundIndex == index && _playing == playing) return;
    _backgroundIndex = index;
    _playing = playing;
    _enqueue(_apply);
  }

  bool toggleEnabled() {
    if (_disposed) return _enabled;
    _enabled = !_enabled;
    _enqueue(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefKey, _enabled);
      } catch (error) {
        debugPrint('CANICAS MUSIC: guardar preferencia: $error');
      }
      await _apply();
    });
    return _enabled;
  }

  Future<void> _apply() async {
    if (_disposed) return;
    if (!_enabled || !_playing || !_appVisible || _backgroundIndex == null) {
      if (_loadedFile != null && _player.state == PlayerState.playing) {
        await _player.pause();
      }
      return;
    }
    final file = _themes[_backgroundIndex!];
    if (_loadedFile != file) {
      await _player.stop();
      _loadedFile = null;
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(
        AssetSource('audio/marbles/music/$file'),
        volume: _musicVolume,
      );
      _loadedFile = file;
    } else if (_player.state != PlayerState.playing) {
      await _player.resume();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await _ready;
      await _operations;
      await _player.stop();
    } catch (_) {}
    await _player.dispose();
  }
}
