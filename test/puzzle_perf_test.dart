import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/coin_sort/coin_sort_logic.dart' as cs;
import 'package:investor_game/features/puzzles/link_dots/link_dots_logic.dart';
import 'package:investor_game/features/puzzles/nonogram/nonogram_logic.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/sudoku/sudoku_logic.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_codec.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_logic.dart';

/// Times the level-building logic (no widgets) for levels 1 to 60 and prints worst and median per puzzle.
/// Limits are generous so the test is not flaky; the printed table is what matters.
void main() {
  final asset = File('assets/puzzles/unblock_levels.json').readAsStringSync();
  final builders = <String, void Function(int level, int seed)>{
    'coin_sort build (generate+par)': (l, s) => cs.parFor(cs.generateLevel(l, s)),
    'coin_sort hint (lazy)': (l, s) => cs.hintMove(cs.generateLevel(l, s)),
    'unblock (offline generator)': (l, s) => UnblockLevel.generate(l, s),
    'unblock (asset parse, runtime)': (l, s) => parseUnblockLevels(asset),
    'link_dots': (l, s) => generateLinkDots(l, s),
    'sudoku': (l, s) => generateSudoku(l, s),
    'nonogram': (l, s) => NonogramData.generate(l, s),
  };

  test('level build times', () {
    final lines = <String>[];
    final stats = <String, (double, double)>{};
    builders.forEach((name, build) {
      final ms = <double>[];
      for (var level = 1; level <= 60; level++) {
        final seed = puzzleSeed(name.split(' ').first, level);
        final sw = Stopwatch()..start();
        build(level, seed);
        ms.add(sw.elapsedMicroseconds / 1000);
      }
      final worst = ms.reduce((a, b) => a > b ? a : b);
      final median = (List.of(ms)..sort())[ms.length ~/ 2];
      lines.add(
        '${name.padRight(32)} worst ${worst.toStringAsFixed(1).padLeft(8)} ms   median ${median.toStringAsFixed(1).padLeft(7)} ms',
      );
      stats[name] = (worst, median);
    });
    // ignore: avoid_print
    print(lines.join('\n'));
    stats.forEach((name, s) {
      if (name.contains('offline')) return; // precomputed into an asset; the generator only runs in tool/
      expect(s.$2, lessThan(60), reason: '$name median');
      expect(s.$1, lessThan(400), reason: '$name worst');
    });
  }, timeout: const Timeout(Duration(minutes: 5)));
}
