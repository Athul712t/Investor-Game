import 'dart:math';

/// Cell states on the player's grid.
const cellEmpty = 0, cellFill = 1, cellMark = 2;

/// Grid size per level: 5 up to 6, 6 up to 12, 7 up to 18, 8 up to 24, then 10 (plateau).
int nonogramSize(int level) => level <= 6 ? 5 : (level <= 12 ? 6 : (level <= 18 ? 7 : (level <= 24 ? 8 : 10)));

/// Lengths of consecutive filled runs, in order. An empty line gives [0].
List<int> lineClue(List<bool> line) {
  final out = <int>[];
  var run = 0;
  for (final f in line) {
    if (f) {
      run++;
    } else if (run > 0) {
      out.add(run);
      run = 0;
    }
  }
  if (run > 0) out.add(run);
  return out.isEmpty ? const [0] : out;
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class NonogramData {
  NonogramData(this.n, this.picture)
    : rowClues = [
        for (var r = 0; r < n; r++) lineClue([for (var c = 0; c < n; c++) picture[r * n + c]]),
      ],
      colClues = [
        for (var c = 0; c < n; c++) lineClue([for (var r = 0; r < n; r++) picture[r * n + c]]),
      ];

  final int n;

  /// Row-major, n*n. The generator's solution.
  final List<bool> picture;
  final List<List<int>> rowClues, colClues;

  int get filled => picture.where((b) => b).length;

  /// Every filled cell is a tap at best, so a bit of slack for drags and slips.
  int get par => (filled * 1.1).ceil();

  List<bool> _row(List<int> g, int r) => [for (var c = 0; c < n; c++) g[r * n + c] == cellFill];
  List<bool> _col(List<int> g, int c) => [for (var r = 0; r < n; r++) g[r * n + c] == cellFill];

  bool rowOk(List<int> g, int r) => _same(lineClue(_row(g, r)), rowClues[r]);
  bool colOk(List<int> g, int c) => _same(lineClue(_col(g, c)), colClues[c]);

  /// Any grid satisfying all clues wins; marks are ignored.
  bool solved(List<int> g) {
    for (var i = 0; i < n; i++) {
      if (!rowOk(g, i) || !colOk(g, i)) return false;
    }
    return true;
  }

  /// Next hint as (cell index, newState), or null when nothing is left to say.
  /// A satisfied line with empty cells gets X marks; otherwise a picture cell is filled
  /// (a wrongly filled cell is cleared once the picture is fully covered).
  (int, int)? hint(List<int> g) {
    for (var i = 0; i < n; i++) {
      if (rowOk(g, i)) {
        for (var c = 0; c < n; c++) {
          if (g[i * n + c] == cellEmpty) return (i * n + c, cellMark);
        }
      }
      if (colOk(g, i)) {
        for (var r = 0; r < n; r++) {
          if (g[r * n + i] == cellEmpty) return (r * n + i, cellMark);
        }
      }
    }
    for (var i = 0; i < n * n; i++) {
      if (picture[i] && g[i] != cellFill) return (i, cellFill);
    }
    for (var i = 0; i < n * n; i++) {
      if (!picture[i] && g[i] == cellFill) return (i, cellEmpty);
    }
    return null;
  }

  factory NonogramData.generate(int level, int seed) {
    final n = nonogramSize(level);
    final rnd = Random(seed);
    // Mirrored halves look like coins and gems; the big board mixes in plain random pictures.
    final mirror = n <= 8 || rnd.nextBool();
    List<bool>? best;
    for (var attempt = 0; attempt < 400; attempt++) {
      final p = List.filled(n * n, false);
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < (mirror ? (n + 1) ~/ 2 : n); c++) {
          final on = rnd.nextDouble() < 0.58;
          p[r * n + c] = on;
          if (mirror) p[r * n + (n - 1 - c)] = on;
        }
      }
      final d = p.where((b) => b).length / (n * n);
      final d0 = NonogramData(n, p);
      final live = d0.rowClues.every((c) => c[0] != 0) && d0.colClues.every((c) => c[0] != 0);
      if (live && d >= 0.5 && d <= 0.68) return d0;
      if (live) best ??= p;
    }
    // Practically unreachable: fall back to a plus shape, which is always valid.
    return NonogramData(n, best ?? [for (var i = 0; i < n * n; i++) i ~/ n == n ~/ 2 || i % n == n ~/ 2]);
  }
}
