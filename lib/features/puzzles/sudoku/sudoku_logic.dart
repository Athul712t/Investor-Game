/// Pure logic for Mini Sudoku: grid sizes, seeded generation with a uniqueness-checking solver,
/// conflicts, win detection and hints. Cells are row-major; 0 is empty, symbols are 1..n.
library;

/// Grid size and box shape for a level: 4x4 with 2x2 boxes up to level 12, then 6x6 with 2x3 boxes.
({int n, int boxR, int boxC}) sudokuShape(int level) =>
    level <= 12 ? (n: 4, boxR: 2, boxC: 2) : (n: 6, boxR: 2, boxC: 3);

/// How many cells stay given: 4x4 falls 10 to 6 over levels 1..12, 6x6 falls 24 to 14 over 13..30, then plateaus.
int sudokuTargetGivens(int level) {
  if (level <= 12) return (10 - 4 * (level - 1) / 11).round();
  return (24 - 10 * ((level - 13) / 17).clamp(0.0, 1.0)).round();
}

class SudokuBoard {
  SudokuBoard(this.n, this.boxR, this.boxC, this.solution, this.givens);
  final int n, boxR, boxC;
  final List<int> solution;

  /// The start grid: solution values where given, 0 elsewhere.
  final List<int> givens;

  int get emptyCount => givens.where((v) => v == 0).length;

  /// Fair par: one placement per empty cell.
  int get par => emptyCount;

  /// Cells sharing a row, column or box with [i] (excluding [i]).
  List<int> peers(int i) => _peers(n, boxR, boxC, i);
}

List<int> _peers(int n, int boxR, int boxC, int i) {
  final r = i ~/ n, c = i % n, out = <int>{};
  for (var k = 0; k < n; k++) {
    out
      ..add(r * n + k)
      ..add(k * n + c);
  }
  final r0 = r - r % boxR, c0 = c - c % boxC;
  for (var y = 0; y < boxR; y++) {
    for (var x = 0; x < boxC; x++) {
      out.add((r0 + y) * n + c0 + x);
    }
  }
  return (out..remove(i)).toList();
}

class _Rng {
  _Rng(int seed) : _s = (seed ^ 0x9e3779b9) & 0xffffffff {
    if (_s == 0) _s = 1;
    for (var i = 0; i < 4; i++) {
      next();
    }
  }
  int _s;
  int next() {
    _s ^= (_s << 13) & 0xffffffff;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xffffffff;
    return _s;
  }

  int below(int n) => next() % n;
  List<int> perm(int n) {
    final l = List<int>.generate(n, (i) => i);
    for (var i = n - 1; i > 0; i--) {
      final j = below(i + 1);
      final t = l[i];
      l[i] = l[j];
      l[j] = t;
    }
    return l;
  }
}

/// Builds the level: a shuffled valid grid, then seeded removal while the solution stays unique.
SudokuBoard generateSudoku(int level, int seed) {
  final (:n, :boxR, :boxC) = sudokuShape(level);
  final rng = _Rng(seed);
  final bands = n ~/ boxR, stacks = n ~/ boxC;
  List<int> axis(int groups, int size) => [
    for (final g in rng.perm(groups))
      for (final k in rng.perm(size)) g * size + k,
  ];
  final rows = axis(bands, boxR), cols = axis(stacks, boxC), label = rng.perm(n);
  final solution = [
    for (final r in rows)
      for (final c in cols) label[(boxC * (r % boxR) + r ~/ boxR + c) % n] + 1,
  ];
  final givens = List<int>.of(solution);
  var left = n * n;
  final target = sudokuTargetGivens(level);
  for (final i in rng.perm(n * n)) {
    if (left <= target) break;
    final v = givens[i];
    givens[i] = 0;
    if (countSudokuSolutions(givens, n, boxR, boxC, limit: 2) == 1) {
      left--;
    } else {
      givens[i] = v;
    }
  }
  return SudokuBoard(n, boxR, boxC, solution, givens);
}

/// Counts solutions of [grid] (stops at [limit]). Backtracking on the most constrained cell.
int countSudokuSolutions(List<int> grid, int n, int boxR, int boxC, {int limit = 2}) {
  final g = List<int>.of(grid);
  final peers = [for (var i = 0; i < n * n; i++) _peers(n, boxR, boxC, i)];
  int mask(int i) {
    var m = 0;
    for (final p in peers[i]) {
      if (g[p] != 0) m |= 1 << g[p];
    }
    return m;
  }

  // A given that already clashes means no solution.
  for (var i = 0; i < g.length; i++) {
    if (g[i] != 0 && peers[i].any((p) => g[p] == g[i])) return 0;
  }
  var count = 0;
  void solve() {
    var best = -1, bestMask = 0, bestOpen = n + 1;
    for (var i = 0; i < g.length; i++) {
      if (g[i] != 0) continue;
      final m = mask(i);
      var open = 0;
      for (var v = 1; v <= n; v++) {
        if (m & (1 << v) == 0) open++;
      }
      if (open < bestOpen) {
        best = i;
        bestMask = m;
        bestOpen = open;
        if (open == 0) return;
      }
    }
    if (best < 0) {
      count++;
      return;
    }
    for (var v = 1; v <= n && count < limit; v++) {
      if (bestMask & (1 << v) != 0) continue;
      g[best] = v;
      solve();
      g[best] = 0;
    }
  }

  solve();
  return count;
}

/// Cells whose symbol is repeated in their row, column or box.
Set<int> sudokuConflicts(List<int> grid, int n, int boxR, int boxC) {
  final out = <int>{};
  for (var i = 0; i < grid.length; i++) {
    if (grid[i] == 0) continue;
    for (final p in _peers(n, boxR, boxC, i)) {
      if (grid[p] == grid[i]) {
        out
          ..add(i)
          ..add(p);
      }
    }
  }
  return out;
}

bool sudokuSolved(List<int> grid, int n, int boxR, int boxC) =>
    !grid.contains(0) && sudokuConflicts(grid, n, boxR, boxC).isEmpty;

/// Cells of the row, column and box of [i] that are completely and validly filled (for the "tick" flash).
Set<int> sudokuCompletedUnits(List<int> grid, int n, int boxR, int boxC, int i) {
  final r = i ~/ n, c = i % n, r0 = r - r % boxR, c0 = c - c % boxC;
  final units = [
    [for (var k = 0; k < n; k++) r * n + k],
    [for (var k = 0; k < n; k++) k * n + c],
    [
      for (var y = 0; y < boxR; y++)
        for (var x = 0; x < boxC; x++) (r0 + y) * n + c0 + x,
    ],
  ];
  final out = <int>{};
  for (final u in units) {
    final vals = u.map((k) => grid[k]).toSet();
    if (!vals.contains(0) && vals.length == n) out.addAll(u);
  }
  return out;
}

/// The cell a hint points at: the empty cell with the fewest candidates (a naked single when one exists),
/// else a wrong player entry. Null when nothing is left to fix.
int? sudokuHintCell(SudokuBoard b, List<int> grid) {
  int? best;
  var bestOpen = b.n + 1;
  for (var i = 0; i < grid.length; i++) {
    if (grid[i] != 0) continue;
    final used = {for (final p in b.peers(i)) grid[p]};
    final open = b.n - used.where((v) => v != 0).length;
    if (open < bestOpen) {
      best = i;
      bestOpen = open;
    }
  }
  if (best != null) return best;
  for (var i = 0; i < grid.length; i++) {
    if (grid[i] != b.solution[i]) return i;
  }
  return null;
}
