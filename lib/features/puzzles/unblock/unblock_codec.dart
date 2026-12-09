import 'dart:convert';

import 'unblock_logic.dart';

/// Levels 1..[kPrecomputedLevels] ship as an asset; later levels reuse 31..60 in a cycle (61 uses 31, 91 uses 31 again).
const kPrecomputedLevels = 60;
const _plateauStart = 31;

/// Which precomputed level a level number plays.
int mappedLevel(int level) {
  if (level <= kPrecomputedLevels) return level < 1 ? 1 : level;
  return _plateauStart + (level - _plateauStart) % (kPrecomputedLevels - _plateauStart + 1);
}

/// `{"v":1,"levels":[{"b":[[horizontal 0/1, len, lane],...],"s":[start positions],"par":n}, ...]}`, level 1 first.
String encodeUnblockLevels(List<UnblockLevel> levels) => jsonEncode({
  'v': 1,
  'levels': [
    for (final l in levels)
      {
        'b': [
          for (final b in l.blocks) [b.horizontal ? 1 : 0, b.len, b.lane],
        ],
        's': l.start,
        'par': l.par,
      },
  ],
});

/// Parses the asset. Never throws: anything malformed (wrong count, overlap, block off the board) gives null.
List<UnblockLevel>? parseUnblockLevels(String? source) {
  try {
    final list = (jsonDecode(source ?? '') as Map)['levels'] as List;
    if (list.length != kPrecomputedLevels) return null;
    final out = <UnblockLevel>[];
    for (final e in list) {
      final blocks = [for (final b in e['b'] as List) Block((b[0] as int) == 1, b[1] as int, b[2] as int)];
      final start = [for (final p in e['s'] as List) p as int];
      final par = e['par'] as int;
      if (blocks.length != start.length || blocks.isEmpty || par < 1 || !_valid(blocks, start)) return null;
      out.add(UnblockLevel(blocks, start, par));
    }
    return out;
  } catch (_) {
    return null;
  }
}

bool _valid(List<Block> blocks, List<int> pos) {
  final g = List<int>.filled(kVaultSize * kVaultSize, -1);
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b.len < 2 || b.lane < 0 || b.lane >= kVaultSize || pos[i] < 0 || pos[i] + b.len > kVaultSize) return false;
    for (var k = 0; k < b.len; k++) {
      final c = b.horizontal ? b.lane * kVaultSize + pos[i] + k : (pos[i] + k) * kVaultSize + b.lane;
      if (g[c] != -1) return false;
      g[c] = i;
    }
  }
  final gold = blocks[0];
  return gold.horizontal && gold.len == 2 && gold.lane == kGoldLane;
}
