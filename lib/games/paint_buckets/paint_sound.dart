import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../../services/game_audio_context.dart';
import 'sand_flow.dart';

enum PaintCue { select, sandA, sandB, full, blocked, unlock, victory, reset }

class PaintSound {
  static const _files = <PaintCue, String>{
    PaintCue.select: 'paint_select.wav',
    PaintCue.sandA: 'paint_sand_a.wav',
    PaintCue.sandB: 'paint_sand_b.wav',
    PaintCue.full: 'paint_full.wav',
    PaintCue.blocked: 'paint_blocked.wav',
    PaintCue.unlock: 'paint_unlock.wav',
    PaintCue.victory: 'paint_victory.wav',
    PaintCue.reset: 'paint_reset.wav',
  };
  final Map<PaintCue, Future<AudioPool?>> _pools = {};
  final List<({double start, double end})> _windows = [];
  final List<double> _completions = [];
  bool _disposed = false, _foreground = true;
  int _window = 0, _completion = 0, _sandVariant = 0;
  double _lastSand = -1000, _lastFull = -1000;
  int _generation = 0;

  Future<AudioPool?> _load(PaintCue cue) async {
    try {
      final path = 'audio/${_files[cue]!}';
      await rootBundle.load('assets/$path');
      final pool = await AudioPool.create(
        source: AssetSource(path),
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
    if (_disposed) return;
    for (final cue in PaintCue.values) {
      _pools.putIfAbsent(cue, () => _load(cue));
    }
  }

  Future<void> play(PaintCue cue, {int? generation}) async {
    if (_disposed || !_foreground) return;
    final requested = DateTime.now();
    try {
      final pool = await _pools.putIfAbsent(cue, () => _load(cue));
      if (_disposed ||
          !_foreground ||
          pool == null ||
          (generation != null && generation != _generation) ||
          DateTime.now().difference(requested).inMilliseconds > 180) {
        return;
      }
      await pool.start(
        volume: switch (cue) {
          PaintCue.sandA || PaintCue.sandB => .32,
          PaintCue.select => .43,
          PaintCue.full => .46,
          PaintCue.blocked => .39,
          PaintCue.reset => .35,
          PaintCue.unlock => .50,
          PaintCue.victory => .56,
        },
      );
    } catch (_) {}
  }

  void setForeground(bool value) {
    _foreground = value;
  }

  void begin(SandFlow flow) {
    end();
    final ordered = flow.releases.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    for (final release in ordered) {
      if (_windows.isEmpty || release.start > _windows.last.end + 35) {
        _windows.add((start: release.start, end: release.end));
      } else if (release.end > _windows.last.end) {
        _windows[_windows.length - 1] = (
          start: _windows.last.start,
          end: release.end,
        );
      }
    }
    _completions.addAll(flow.finishedAt.values.toList()..sort());
  }

  void tick(double now) {
    if (_disposed) return;
    while (_window < _windows.length && now >= _windows[_window].end) {
      _window++;
    }
    if (_foreground &&
        _window < _windows.length &&
        now >= _windows[_window].start &&
        now - _lastSand >= 180) {
      _lastSand = now;
      final cue = _sandVariant++ % 2 == 0 ? PaintCue.sandA : PaintCue.sandB;
      unawaited(play(cue, generation: _generation));
    }
    var finished = false;
    while (_completion < _completions.length &&
        now >= _completions[_completion]) {
      _completion++;
      finished = true;
    }
    if (_foreground && finished && now - _lastFull >= 95) {
      _lastFull = now;
      unawaited(play(PaintCue.full));
    }
  }

  void end() {
    _generation++;
    _windows.clear();
    _completions.clear();
    _window = 0;
    _completion = 0;
    _lastSand = -1000;
    _lastFull = -1000;
  }

  Future<void> dispose() async {
    _disposed = true;
    end();
    final pending = _pools.values.toList();
    _pools.clear();
    for (final future in pending) {
      try {
        final pool = await future;
        await pool?.dispose();
      } catch (_) {}
    }
  }
}
