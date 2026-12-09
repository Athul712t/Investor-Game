import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/nonogram/nonogram_logic.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

List<int> _grid(List<bool> p) => [for (final b in p) b ? cellFill : cellEmpty];

void main() {
  test('line clues', () {
    expect(lineClue([true, true, false, true, false]), [2, 1]);
    expect(lineClue([false, false]), [0]);
    expect(lineClue([true, true, true]), [3]);
  });

  test('sizes follow the level bands', () {
    expect([1, 6, 7, 12, 13, 18, 19, 24, 25, 60].map(nonogramSize), [5, 5, 6, 6, 7, 7, 8, 8, 10, 10]);
  });

  test('picture wins, marks ignored, a different valid solution wins too', () {
    final d = NonogramData(2, [true, false, false, true]);
    final g = _grid(d.picture);
    expect(d.solved(g), isTrue);
    g[1] = cellMark;
    expect(d.solved(g), isTrue);
    expect(d.solved(List.filled(4, cellEmpty)), isFalse);
    // Clues (1)(1) / (1)(1): the other diagonal is also a solution.
    expect(d.solved([cellEmpty, cellFill, cellFill, cellEmpty]), isTrue);
    expect(d.solved([cellFill, cellFill, cellEmpty, cellEmpty]), isFalse);
  });

  test('deterministic and valid for levels 1 to 60', () {
    for (var l = 1; l <= 60; l++) {
      final seed = puzzleSeed('nonogram', l);
      final a = NonogramData.generate(l, seed), b = NonogramData.generate(l, seed);
      expect(a.picture, b.picture);
      expect(a.n, nonogramSize(l));
      expect(a.solved(_grid(a.picture)), isTrue);
      expect(a.rowClues.every((c) => c[0] > 0) && a.colClues.every((c) => c[0] > 0), isTrue, reason: 'level $l');
      final dens = a.filled / (a.n * a.n);
      expect(dens, inInclusiveRange(0.4, 0.75), reason: 'level $l');
      expect(a.par, (a.filled * 1.1).ceil());
    }
  });

  test('hints lead to a solved grid', () {
    final d = NonogramData.generate(3, puzzleSeed('nonogram', 3));
    final g = List.filled(d.n * d.n, cellEmpty);
    for (var i = 0; i < 500 && !d.solved(g); i++) {
      final h = d.hint(g)!;
      g[h.$1] = h.$2;
    }
    expect(d.solved(g), isTrue);
  });
}
