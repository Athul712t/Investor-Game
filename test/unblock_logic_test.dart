import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_logic.dart';

void main() {
  test('levels 1 to 60 are solvable, par equals the BFS optimum, in band, deterministic', () {
    for (var l = 1; l <= 60; l++) {
      final seed = puzzleSeed('unblock', l);
      final a = UnblockLevel.generate(l, seed), b = UnblockLevel.generate(l, seed);
      expect(a.start, b.start, reason: 'level $l');
      expect(a.par, b.par);
      final sol = solve(a.blocks, a.start)!;
      expect(sol.length, a.par, reason: 'level $l');
      final (lo, hi) = UnblockLevel.band(l);
      expect(a.par, inInclusiveRange(lo, hi), reason: 'level $l par ${a.par}');
      final p = List<int>.of(a.start);
      for (final (i, t) in sol) {
        final (r0, r1) = slideRange(a.blocks, p, i);
        expect(t, inInclusiveRange(r0, r1));
        p[i] = t;
      }
      expect(isSolved(p), isTrue);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('a block cannot slide through another or off the board', () {
    // gold on row 2 at col 0..1, a vertical 3-block in column 3 rows 1..3, a horizontal block on row 0.
    const blocks = [Block(true, 2, 2), Block(false, 3, 3), Block(true, 2, 0)];
    final pos = [0, 1, 4];
    expect(slideRange(blocks, pos, 0), (0, 1)); // stopped by column 3
    expect(slideRange(blocks, pos, 1), (0, 3)); // rows 0..2 above, edge below; row 0 col 3 is free
    expect(slideRange(blocks, pos, 2), (0, 4));
  });
}
