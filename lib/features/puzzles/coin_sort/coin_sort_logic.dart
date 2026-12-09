import 'dart:math';

/// Jars hold coin colour ids bottom to top.
typedef Jars = List<List<int>>;
typedef Pour = (int from, int to);

const jarCapacity = 4;

Jars cloneJars(Jars s) => [for (final j in s) List<int>.of(j)];

/// Length of the run of equal colours on top of [j].
int topRun(List<int> j) {
  if (j.isEmpty) return 0;
  var n = 1;
  while (n < j.length && j[j.length - 1 - n] == j.last) {
    n++;
  }
  return n;
}

bool isUniform(List<int> j) => j.every((c) => c == j.first);

/// Full jar of one colour.
bool isComplete(List<int> j) => j.length == jarCapacity && isUniform(j);

/// Pouring is legal into an empty jar or onto the same colour with room left.
bool canPour(Jars s, int a, int b) {
  if (a == b || s[a].isEmpty || s[b].length >= jarCapacity) return false;
  return s[b].isEmpty || s[b].last == s[a].last;
}

/// Moves as many coins of the top run as fit. Returns how many moved.
int pour(Jars s, int a, int b) {
  final k = min(topRun(s[a]), jarCapacity - s[b].length);
  final c = s[a].last;
  s[a].removeRange(s[a].length - k, s[a].length);
  s[b].addAll(List.filled(k, c));
  return k;
}

/// Every non-empty jar holds one colour and each colour lives in a single jar.
bool isSolved(Jars s) {
  final seen = <int>{};
  for (final j in s) {
    if (j.isEmpty) continue;
    if (!isUniform(j) || !seen.add(j.first)) return false;
  }
  return true;
}

/// Colours per level: 2 at level 1, one more every two levels, 9 at most. Two empty jars always.
int colourCount(int level) => min(9, 2 + (level - 1) ~/ 2);

Jars _solvedBoard(int colours) => [
  for (var c = 0; c < colours; c++) List.filled(jarCapacity, c, growable: true),
  <int>[],
  <int>[],
];

/// Starts from the solved board and applies random reverse pours. Each reverse pour is the exact inverse of a legal
/// forward pour (moves part of a same-colour top run onto a jar whose top differs), so the level is solvable by
/// construction. From level 20 the mixing amount varies but the colour count stays.
Jars generateLevel(int level, int seed) {
  final rng = Random(seed);
  final colours = colourCount(level);
  var steps = 4 + min(level, 30) * 2 + colours * 2;
  if (level >= 20) steps += rng.nextInt(16);
  final s = _solvedBoard(colours);
  for (var i = 0; i < steps + 12; i++) {
    if (i >= steps && !isSolved(s)) break;
    final options = <(int, int, int)>[];
    for (var b = 0; b < s.length; b++) {
      final run = topRun(s[b]);
      for (var k = 1; k <= run; k++) {
        if (k < run || k == s[b].length) {
          for (var a = 0; a < s.length; a++) {
            if (a == b || jarCapacity - s[a].length < k) continue;
            if (s[a].isEmpty || s[a].last != s[b].last) options.add((a, b, k));
          }
        }
      }
    }
    if (options.isEmpty) break;
    final (a, b, k) = options[rng.nextInt(options.length)];
    final c = s[b].last;
    s[b].removeRange(s[b].length - k, s[b].length);
    s[a].addAll(List.filled(k, c));
  }
  return s;
}

String _key(Jars s) {
  final parts = [for (final j in s) String.fromCharCodes(j.map((c) => c + 65))]..sort();
  return parts.join('|');
}

int _heuristic(Jars s) {
  var runs = 0;
  final colours = <int>{};
  for (final j in s) {
    for (var i = 0; i < j.length; i++) {
      colours.add(j[i]);
      if (i == 0 || j[i] != j[i - 1]) runs++;
    }
  }
  return runs - colours.length;
}

class _Node {
  _Node(this.jars, this.parent, this.move, this.g, this.f);
  final Jars jars;
  final _Node? parent;
  final Pour? move;
  final int g;
  final double f;
}

/// Weighted A* over canonical states, capped at [maxStates] expansions. Returns the pours from [start], or null.
List<Pour>? solve(Jars start, {int maxStates = 20000}) {
  if (isSolved(start)) return const [];
  final heap = <_Node>[];
  void swap(int x, int y) {
    final t = heap[x];
    heap[x] = heap[y];
    heap[y] = t;
  }

  void push(_Node n) {
    heap.add(n);
    var i = heap.length - 1;
    while (i > 0) {
      final p = (i - 1) ~/ 2;
      if (heap[p].f <= heap[i].f) break;
      swap(p, i);
      i = p;
    }
  }

  _Node pop() {
    final top = heap.first;
    final last = heap.removeLast();
    if (heap.isNotEmpty) {
      heap[0] = last;
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        if (l < heap.length && heap[l].f < heap[m].f) m = l;
        if (r < heap.length && heap[r].f < heap[m].f) m = r;
        if (m == i) break;
        swap(m, i);
        i = m;
      }
    }
    return top;
  }

  final seen = <String>{_key(start)};
  push(_Node(start, null, null, 0, 0));
  var expanded = 0;
  while (heap.isNotEmpty && expanded++ < maxStates) {
    final n = pop();
    for (var a = 0; a < n.jars.length; a++) {
      if (n.jars[a].isEmpty || isComplete(n.jars[a])) continue;
      for (var b = 0; b < n.jars.length; b++) {
        if (!canPour(n.jars, a, b)) continue;
        if (n.jars[b].isEmpty && isUniform(n.jars[a])) continue; // only relocates a pure jar
        final next = cloneJars(n.jars);
        pour(next, a, b);
        if (!seen.add(_key(next))) continue;
        final child = _Node(next, n, (a, b), n.g + 1, n.g + 1 + 1.5 * _heuristic(next));
        if (isSolved(next)) {
          final path = <Pour>[];
          for (_Node? c = child; c?.move != null; c = c!.parent) {
            path.add(c!.move!);
          }
          return path.reversed.toList();
        }
        push(child);
      }
    }
  }
  return null;
}

/// First move of a solution, else a legal move that merges onto the same colour, else any legal move.
Pour? hintMove(Jars s) {
  final path = solve(s, maxStates: 4000);
  if (path != null && path.isNotEmpty) return path.first;
  Pour? any;
  for (var a = 0; a < s.length; a++) {
    if (isComplete(s[a])) continue;
    for (var b = 0; b < s.length; b++) {
      if (!canPour(s, a, b)) continue;
      if (s[b].isNotEmpty) return (a, b);
      any ??= (a, b);
    }
  }
  return any;
}

/// Fair par for a level: the solver's move count, else a rough estimate.
int parFor(Jars start) => solve(start)?.length ?? (start.length * 2);
