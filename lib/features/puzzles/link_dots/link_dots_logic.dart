import 'dart:math';

/// One level: an [n] x [n] grid (cell = row * n + col), pairs of dot cells and the generator's
/// solution path for each pair (from `ends[i].$1` to `ends[i].$2`).
class LinkDotsBoard {
  const LinkDotsBoard(this.n, this.ends, this.solution);
  final int n;
  final List<(int, int)> ends;
  final List<List<int>> solution;

  int get pairs => ends.length;
  int get par => pairs;
}

/// Grid size and pair count for [level]; grows to 8x8 with 6 or 7 pairs at about level 30, then plateaus.
(int size, int pairs) linkDotsShape(int level, int seed) {
  final t = level.clamp(1, 30);
  if (t <= 3) return (4, t < 3 ? 2 : 3);
  if (t <= 9) return (5, t <= 6 ? 3 : 4);
  if (t <= 16) return (6, t <= 13 ? 4 : 5);
  if (t <= 23) return (7, t <= 20 ? 5 : 6);
  return (8, level >= 30 ? 6 + (seed >> 3 & 1) : 6);
}

/// Lays out disjoint random simple paths (min length 3) and uses their ends as the pairs,
/// so every board is solvable by construction. Deterministic for a given [level] and [seed].
LinkDotsBoard generateLinkDots(int level, int seed) {
  final (n, pairs) = linkDotsShape(level, seed);
  final rnd = Random(seed ^ (level * 7919));
  final cells = n * n;
  final maxLen = max(3, (cells * 0.7 / pairs).round());
  while (true) {
    final used = List<bool>.filled(cells, false);
    final paths = <List<int>>[];
    for (var k = 0; k < pairs; k++) {
      final p = _walk(n, used, rnd, 3 + rnd.nextInt(maxLen - 2));
      if (p == null) break;
      for (final c in p) {
        used[c] = true;
      }
      paths.add(p);
    }
    if (paths.length == pairs) {
      return LinkDotsBoard(n, [for (final p in paths) (p.first, p.last)], paths);
    }
  }
}

List<int>? _walk(int n, List<bool> used, Random rnd, int target) {
  for (var tries = 0; tries < 30; tries++) {
    final start = rnd.nextInt(n * n);
    if (used[start]) continue;
    final path = [start];
    final inPath = {start};
    while (path.length < target) {
      final opts = [
        for (final c in neighbours(n, path.last))
          if (!used[c] && !inPath.contains(c)) c,
      ];
      if (opts.isEmpty) break;
      final c = opts[rnd.nextInt(opts.length)];
      path.add(c);
      inPath.add(c);
    }
    if (path.length >= 3) return path;
  }
  return null;
}

List<int> neighbours(int n, int c) {
  final r = c ~/ n, col = c % n;
  return [if (r > 0) c - n, if (r < n - 1) c + n, if (col > 0) c - 1, if (col < n - 1) c + 1];
}

/// Player's paths. `paths[i]` is empty or starts on a dot of pair i; it is connected when it ends on the twin.
/// A move = one drag that ends connected (see [release]); redrawing a connected colour is another move.
class LinkDotsState {
  LinkDotsState(this.board) : paths = List.generate(board.pairs, (_) => <int>[]) {
    for (var i = 0; i < board.pairs; i++) {
      dotAt[board.ends[i].$1] = i;
      dotAt[board.ends[i].$2] = i;
    }
  }

  final LinkDotsBoard board;
  final List<List<int>> paths;
  final dotAt = <int, int>{};
  final _history = <List<List<int>>>[];
  List<List<int>> _snapshot = const [];
  int? _active; // colour being dragged

  int get moves => _history.length;
  bool get canUndo => _history.isNotEmpty;
  int? get activeColour => _active;

  int _twin(int i, int from) => board.ends[i].$1 == from ? board.ends[i].$2 : board.ends[i].$1;

  bool isConnected(int i) => paths[i].length > 1 && paths[i].last == _twin(i, paths[i].first);
  int get connectedCount => [
    for (var i = 0; i < board.pairs; i++)
      if (isConnected(i)) i,
  ].length;
  bool get solved => connectedCount == board.pairs;

  /// Colour whose path covers [cell], or -1.
  int owner(int cell) {
    for (var i = 0; i < paths.length; i++) {
      if (paths[i].contains(cell)) return i;
    }
    return -1;
  }

  /// Pressing a dot starts a fresh path for its colour (the old one is erased). False if [cell] is not a dot.
  bool begin(int cell) {
    final c = dotAt[cell];
    if (c == null) return false;
    _snapshot = [
      for (final p in paths) [...p],
    ];
    paths[c] = [cell];
    _active = c;
    return true;
  }

  /// Drags the active path toward [target], one cell at a time along the dominant axis.
  /// Returns how many cells were added.
  int moveTo(int target) {
    final c = _active;
    if (c == null) return 0;
    final n = board.n;
    var added = 0;
    for (var guard = 0; guard < 2 * n; guard++) {
      final p = paths[c];
      final i = p.indexOf(target);
      if (i >= 0) {
        if (i < p.length - 1) paths[c] = p.sublist(0, i + 1); // dragging back shortens
        break;
      }
      if (isConnected(c)) break;
      final head = p.last;
      final dr = target ~/ n - head ~/ n, dc = target % n - head % n;
      if (!_enter(c, dr.abs() >= dc.abs() ? head + dr.sign * n : head + dc.sign)) break;
      added++;
    }
    return added;
  }

  bool _enter(int c, int cell) {
    final p = paths[c];
    final d = dotAt[cell];
    if (p.contains(cell)) return false;
    if (d != null && (d != c || cell != _twin(c, p.first))) return false;
    final o = owner(cell);
    if (o >= 0 && o != c) paths[o] = []; // cutting another colour's path
    p.add(cell);
    return true;
  }

  /// Ends the drag. An unfinished path is removed. Returns true when this drag connected its pair.
  bool release() {
    final c = _active;
    _active = null;
    if (c == null) return false;
    if (!isConnected(c)) {
      paths[c] = [];
      return false;
    }
    _history.add(_snapshot);
    return true;
  }

  void undo() {
    if (_history.isEmpty) return;
    final s = _history.removeLast();
    for (var i = 0; i < paths.length; i++) {
      paths[i] = [...s[i]];
    }
  }

  void restart() {
    _history.clear();
    _active = null;
    for (var i = 0; i < paths.length; i++) {
      paths[i] = [];
    }
  }

  /// The shortest solution path among pairs not yet connected, with its colour; null when solved.
  (int, List<int>)? hint() {
    int? best;
    for (var i = 0; i < board.pairs; i++) {
      if (!isConnected(i) && (best == null || board.solution[i].length < board.solution[best].length)) best = i;
    }
    return best == null ? null : (best, board.solution[best]);
  }
}
