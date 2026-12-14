class SandGrain {
  const SandGrain(this.id, this.origin);
  final int id, origin;
}

class SandPile {
  SandPile(this.art, this.width, this.height, {this.diagonal = false})
    : _columns = List.generate(
        width,
        (c) => [
          for (var r = height - 1; r >= 0; r--)
            if (art[r * width + c] >= 0) r * width + c,
        ],
      );

  SandPile._(this.art, this.width, this.height, this._columns, this.diagonal);
  final List<int> art;
  final int width, height;
  final bool diagonal;
  final List<List<int>> _columns;
  static const maxSlope = 1;

  SandPile copy() => SandPile._(
    art,
    width,
    height,
    _columns.map((c) => List<int>.of(c)).toList(growable: false),
    diagonal,
  );

  List<int> get heights =>
      _columns.map((c) => c.length).toList(growable: false);

  Map<int, int> get accessibleCounts {
    final counts = <int, int>{};
    for (final column in _columns) {
      if (column.isEmpty) continue;
      final color = art[column.first];
      for (final id in column) {
        if (art[id] != color) break;
        counts[color] = (counts[color] ?? 0) + 1;
      }
    }
    return counts;
  }

  int _matchingColumn(int color, {int first = 0, int? last}) {
    var best = -1;
    for (var c = first; c <= (last ?? width - 1); c++) {
      final column = _columns[c];
      if (column.isEmpty || art[column.first] != color) continue;
      if (best < 0 || column.length > _columns[best].length) best = c;
    }
    return best;
  }

  bool canTake(int color, {int first = 0, int? last}) =>
      _matchingColumn(color, first: first, last: last) >= 0;

  SandGrain? take(int color, {int first = 0, int? last}) {
    final c = _matchingColumn(color, first: first, last: last);
    if (c < 0) return null;
    final id = _columns[c].first;
    if (diagonal) {
      var x = c;
      var y = 0;
      while (true) {
        final above = y + 1;
        final straight = _columns[x].length > above;
        var left = x > 0 && _columns[x - 1].length > above;
        var right = x + 1 < width && _columns[x + 1].length > above;
        if (!straight && !left && !right) {
          _columns[x].removeLast();
          _relax(x);
          break;
        }
        final seed =
            ((id + 1) * 48271 + (y + 1) * 69621 + x * 31337) & 0x7fffffff;
        final roll = (seed ^ (seed >> 9) ^ (seed >> 17)) % 100;
        var source = x;
        if (straight) {
          final colorAbove = art[_columns[x][above]];
          left = left && art[_columns[x - 1][above]] == colorAbove;
          right = right && art[_columns[x + 1][above]] == colorAbove;
        }
        if (!straight || roll < 24) {
          if (left && right) {
            source = roll.isEven ? x - 1 : x + 1;
          } else if (left) {
            source = x - 1;
          } else if (right) {
            source = x + 1;
          }
        }
        _columns[x][y] = _columns[source][above];
        x = source;
        y = above;
      }
    } else {
      _columns[c].removeAt(0);
      _relax(c);
    }
    return SandGrain(id, (height - 1) * width + c);
  }

  void _relax(int changed) {
    final pending = <int>[];
    final queued = List<bool>.filled(width - 1, false);
    void enqueue(int edge) {
      if (edge < 0 || edge >= width - 1 || queued[edge]) return;
      queued[edge] = true;
      pending.add(edge);
    }

    enqueue(changed - 1);
    enqueue(changed);
    for (var cursor = 0; cursor < pending.length; cursor++) {
      final edge = pending[cursor];
      queued[edge] = false;
      final left = _columns[edge], right = _columns[edge + 1];
      final difference = left.length - right.length;
      if (difference.abs() <= maxSlope) continue;
      final high = difference > 0 ? left : right;
      final low = difference > 0 ? right : left;
      low.add(high.removeLast());
      enqueue(edge - 1);
      enqueue(edge);
      enqueue(edge + 1);
    }
  }

  List<int> get positions {
    final result = List<int>.filled(art.length, -1);
    for (var c = 0; c < width; c++) {
      final column = _columns[c];
      for (var r = 0; r < column.length; r++) {
        result[column[r]] = (height - 1 - r) * width + c;
      }
    }
    return result;
  }

  void writeColors(List<int> cells) {
    cells.fillRange(0, cells.length, -1);
    for (var c = 0; c < width; c++) {
      final column = _columns[c];
      for (var r = 0; r < column.length; r++) {
        cells[(height - 1 - r) * width + c] = art[column[r]];
      }
    }
  }
}
