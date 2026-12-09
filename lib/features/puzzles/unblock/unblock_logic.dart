import 'dart:math';

/// Board edge length in cells.
const kVaultSize = 6;

/// The gold bar is always block 0: horizontal, 2 long, on row 2, and it exits on the right edge.
const kGoldLane = 2;
const kGoldWin = kVaultSize - 2; // gold position (its left column) when its right end touches the exit

/// A block that slides along one lane. Its position (offset along the lane) lives outside, in a `List<int>`.
class Block {
  const Block(this.horizontal, this.len, this.lane);
  final bool horizontal;
  final int len;

  /// Row for a horizontal block, column for a vertical one.
  final int lane;
}

bool isSolved(List<int> pos) => pos[0] == kGoldWin;

/// Cell occupancy: block index or -1.
List<int> occupancy(List<Block> blocks, List<int> pos, [int skip = -1]) {
  final g = List<int>.filled(kVaultSize * kVaultSize, -1);
  for (var i = 0; i < blocks.length; i++) {
    if (i == skip) continue;
    final b = blocks[i];
    for (var k = 0; k < b.len; k++) {
      final r = b.horizontal ? b.lane : pos[i] + k;
      final c = b.horizontal ? pos[i] + k : b.lane;
      g[r * kVaultSize + c] = i;
    }
  }
  return g;
}

/// Lowest and highest position block [i] can slide to, stopping at the walls and other blocks.
(int, int) slideRange(List<Block> blocks, List<int> pos, int i) {
  final g = occupancy(blocks, pos, i);
  final b = blocks[i];
  bool free(int p) => g[(b.horizontal ? b.lane : p) * kVaultSize + (b.horizontal ? p : b.lane)] < 0;
  var lo = pos[i], hi = pos[i];
  while (lo > 0 && free(lo - 1)) {
    lo--;
  }
  while (hi + b.len < kVaultSize && free(hi + b.len)) {
    hi++;
  }
  return (lo, hi);
}

int _key(List<int> pos) {
  var k = 0;
  for (final p in pos) {
    k = k * kVaultSize + p;
  }
  return k;
}

List<int> _unkey(int k, int n) {
  final p = List<int>.filled(n, 0);
  for (var i = n - 1; i >= 0; i--) {
    p[i] = k % kVaultSize;
    k ~/= kVaultSize;
  }
  return p;
}

/// Calls [f] for every legal slide from [cur]; one occupancy grid serves all blocks.
void _expand(List<Block> blocks, List<int> cur, void Function(int piece, int to) f) {
  final g = occupancy(blocks, cur);
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    final step = b.horizontal ? 1 : kVaultSize, base = b.horizontal ? b.lane * kVaultSize : b.lane;
    bool free(int p) => g[base + p * step] < 0;
    var lo = cur[i], hi = cur[i];
    while (lo > 0 && free(lo - 1)) {
      lo--;
    }
    while (hi + b.len < kVaultSize && free(hi + b.len)) {
      hi++;
    }
    for (var t = lo; t <= hi; t++) {
      if (t != cur[i]) f(i, t);
    }
  }
}

/// One legal move: block `piece` slides to position `to` (any distance is one move).
typedef Slide = (int piece, int to);

/// Breadth-first search for the shortest list of slides from [start] to a solved board.
/// Returns null when more than [cap] states were seen without finding one.
List<Slide>? solve(List<Block> blocks, List<int> start, {int cap = 120000}) {
  if (isSolved(start)) return const [];
  final n = blocks.length;
  final from = <int, int>{}; // state key -> previous key
  final via = <int, Slide>{};
  final k0 = _key(start);
  from[k0] = -1;
  final queue = [k0];
  List<Slide>? found;
  for (var q = 0; q < queue.length && found == null; q++) {
    final k = queue[q];
    final cur = _unkey(k, n);
    _expand(blocks, cur, (i, t) {
      if (found != null) return;
      final nxt = List<int>.of(cur)..[i] = t;
      final nk = _key(nxt);
      if (from.containsKey(nk)) return;
      from[nk] = k;
      via[nk] = (i, t);
      if (isSolved(nxt)) {
        final path = <Slide>[];
        for (var c = nk; c != k0; c = from[c]!) {
          path.add(via[c]!);
        }
        found = path.reversed.toList();
      }
      queue.add(nk);
    });
    if (from.length > cap) return null;
  }
  return found;
}

/// Every board reachable from [start] (null when more than [cap]) with its true distance to the nearest solved board.
({List<int> keys, List<int> dist})? _analyze(List<Block> blocks, List<int> start, int cap) {
  final n = blocks.length;
  final index = {_key(start): 0};
  final keys = [_key(start)];
  final adj = <List<int>>[];
  for (var q = 0; q < keys.length; q++) {
    final cur = _unkey(keys[q], n), out = <int>[];
    _expand(blocks, cur, (i, t) {
      final nk = _key(List<int>.of(cur)..[i] = t);
      final id = index.putIfAbsent(nk, () {
        keys.add(nk);
        return keys.length - 1;
      });
      out.add(id);
    });
    adj.add(out);
    if (keys.length > cap) return null;
  }
  final dist = List<int>.filled(keys.length, -1), queue = <int>[];
  for (var j = 0; j < keys.length; j++) {
    if (isSolved(_unkey(keys[j], n))) {
      dist[j] = 0;
      queue.add(j);
    }
  }
  for (var q = 0; q < queue.length; q++) {
    for (final m in adj[queue[q]]) {
      if (dist[m] < 0) {
        dist[m] = dist[queue[q]] + 1;
        queue.add(m);
      }
    }
  }
  return (keys: keys, dist: dist);
}

class UnblockLevel {
  const UnblockLevel(this.blocks, this.start, this.par);
  final List<Block> blocks;
  final List<int> start;

  /// Optimal number of moves (BFS), where one move slides one block any distance.
  final int par;

  static final _cache = <int, UnblockLevel>{};
  static UnblockLevel forLevel(int level, int seed) =>
      _cache.putIfAbsent(level * 1000003 + seed, () => generate(level, seed));

  /// Inclusive optimal-move band for a level: 2 to 4 for levels 1 to 5, rising to 12 to 15 at level 30 and staying there.
  static (int, int) band(int level) {
    if (level <= 5) {
      final lo = const [2, 2, 3, 3, 4][level - 1];
      return (lo, min(4, lo + 1));
    }
    final lo = level >= 30 ? 12 : 4 + ((level - 5) * 8 / 25).round();
    return (lo, min(15, lo + 3));
  }

  /// Builds a solved vault (gold at the exit, random blocks) and hill-climbs it by swapping blocks until boards at
  /// the target distance exist. Every board reachable from it by slides is solvable (slides are reversible); one in
  /// the band is picked and its true optimum is measured by BFS from that board.
  static UnblockLevel generate(int level, int seed) {
    final rng = Random(seed);
    final (lo, hi) = band(level);
    var (blocks, pos) = _randomSolved(rng, [], [], 7 + min<int>(5, level ~/ 4));
    var reach = _analyze(blocks, pos, 12000);
    UnblockLevel? best;
    for (var iter = 0; iter < 450; iter++) {
      if (iter % 150 == 149) {
        // Stuck on a plateau: restart from a fresh random layout.
        (blocks, pos) = _randomSolved(rng, [], [], 7 + min<int>(5, level ~/ 4));
        reach = _analyze(blocks, pos, 12000);
      }
      if (reach != null && reach.dist.reduce(max) >= lo) {
        final cands = [
          for (var j = 0; j < reach.keys.length; j++)
            if (reach.dist[j] >= lo && reach.dist[j] <= hi) j,
        ];
        if (cands.isNotEmpty) {
          final j = cands[rng.nextInt(cands.length)];
          return UnblockLevel(blocks, _unkey(reach.keys[j], blocks.length), reach.dist[j]);
        }
      }
      // Swap one block for a new random one; keep the layout when it reaches at least as deep.
      final drop = 1 + rng.nextInt(blocks.length - 1);
      final (nb, np) = _randomSolved(
        rng,
        [
          for (var i = 0; i < blocks.length; i++)
            if (i != drop) blocks[i],
        ],
        [
          for (var i = 0; i < pos.length; i++)
            if (i != drop) pos[i],
        ],
        blocks.length - 1,
      );
      final r = _analyze(nb, np, 12000);
      if (r != null && (reach == null || r.dist.reduce(max) >= reach.dist.reduce(max))) {
        blocks = nb;
        pos = np;
        reach = r;
      }
    }
    if (reach != null) {
      // No board reached the band: take the hardest one (still solvable by construction).
      var j = 0;
      for (var m = 0; m < reach.dist.length; m++) {
        if (reach.dist[m] > reach.dist[j]) j = m;
      }
      best = UnblockLevel(blocks, _unkey(reach.keys[j], blocks.length), reach.dist[j]);
    }
    return best ?? _fallback();
  }

  /// Adds random non-overlapping blocks to a solved layout (gold is block 0) until it has [count] blocks besides gold.
  static (List<Block>, List<int>) _randomSolved(Random rng, List<Block> have, List<int> at, int count) {
    final blocks = have.isEmpty ? <Block>[const Block(true, 2, kGoldLane)] : List.of(have);
    final pos = have.isEmpty ? <int>[kGoldWin] : List.of(at);
    final used = occupancy(blocks, pos);
    for (var t = 0; t < 300 && blocks.length < count + 1; t++) {
      final h = rng.nextBool(), len = rng.nextInt(10) < 7 ? 2 : 3;
      final lane = rng.nextInt(kVaultSize), p = rng.nextInt(kVaultSize - len + 1);
      int idx(int k) => h ? lane * kVaultSize + p + k : (p + k) * kVaultSize + lane;
      if (List.generate(len, idx).any((c) => used[c] >= 0)) continue;
      for (var k = 0; k < len; k++) {
        used[idx(k)] = blocks.length;
      }
      blocks.add(Block(h, len, lane));
      pos.add(p);
    }
    return (blocks, pos);
  }

  static UnblockLevel _fallback() {
    const blocks = [Block(true, 2, kGoldLane), Block(false, 2, 3)];
    return UnblockLevel(blocks, const [1, 1], solve(blocks, const [1, 1])!.length);
  }
}
