// Generates the precomputed puzzle levels 1 to 60 with the in-app generators and writes compact JSON assets.
//
//   dart run tool/gen_puzzle_levels.dart
//
// Writes assets/puzzles/unblock_levels.json (Unblock the Vault: its BFS and hill-climbing generator takes 0.1 to 3 s
// per level, too slow for the UI thread). The other puzzles build in a few ms and stay generated at runtime.
// Levels above 60 reuse levels 31 to 60 in a cycle (see unblock_codec.dart). Seeds match `puzzleSeed(id, level)`.
import 'dart:io';

import 'package:investor_game/features/puzzles/unblock/unblock_codec.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_logic.dart';

/// Same FNV-1a as `puzzleSeed` in puzzle_types.dart (that file imports Flutter, so it cannot be used here).
int _seed(String id, int level) {
  var h = 0x811c9dc5;
  for (final c in '$id#$level'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  return h;
}

void main() {
  final levels = [for (var l = 1; l <= kPrecomputedLevels; l++) UnblockLevel.generate(l, _seed('unblock', l))];
  final json = encodeUnblockLevels(levels);
  File('assets/puzzles/unblock_levels.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(json);
  stdout.writeln('unblock_levels.json: ${json.length} bytes');
}
