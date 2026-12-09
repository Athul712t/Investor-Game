import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/coin_sort/coin_sort_logic.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

void main() {
  test('colour curve and jar count', () {
    expect(colourCount(1), 2);
    expect(colourCount(3), 3);
    expect(colourCount(15), 9);
    expect(colourCount(60), 9);
    expect(generateLevel(1, 7).length, 4);
    expect(generateLevel(15, 7).length, 11);
  });

  test('pour rules', () {
    final s = <List<int>>[
      [0, 1, 1],
      [1],
      [0, 0, 0, 0],
      [],
    ];
    expect(canPour(s, 0, 1), isTrue);
    expect(canPour(s, 0, 2), isFalse); // full
    expect(canPour(s, 0, 3), isTrue);
    expect(canPour(s, 3, 0), isFalse); // empty source
    expect(canPour(s, 2, 1), isFalse); // full source onto other colour
    expect(pour(s, 0, 1), 2);
    expect(s[1], [1, 1, 1]);
    expect(isSolved(s), isFalse);
  });

  test('win detection', () {
    expect(
      isSolved([
        [0, 0],
        [1, 1, 1],
        [],
      ]),
      isTrue,
    );
    expect(
      isSolved([
        [0, 0],
        [0],
      ]),
      isFalse,
    );
  });

  test('levels 1 to 60 are deterministic, unsolved at start and solvable', () {
    for (var level = 1; level <= 60; level++) {
      final seed = puzzleSeed('coin_sort', level);
      final a = generateLevel(level, seed);
      expect(generateLevel(level, seed), a);
      expect(isSolved(a), isFalse, reason: 'level $level');
      expect(a.expand((j) => j).length, colourCount(level) * 4);
      final path = solve(a);
      expect(path, isNotNull, reason: 'level $level');
      final s = cloneJars(a);
      for (final (f, t) in path!) {
        expect(canPour(s, f, t), isTrue);
        pour(s, f, t);
      }
      expect(isSolved(s), isTrue);
      expect(hintMove(a), isNotNull);
    }
  });
}
