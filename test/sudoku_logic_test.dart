import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/sudoku/sudoku_logic.dart';

void main() {
  test('levels 1 to 60 have a unique solution and consistent givens', () {
    for (var l = 1; l <= 60; l++) {
      final b = generateSudoku(l, puzzleSeed('sudoku', l));
      expect(b.n, l <= 12 ? 4 : 6);
      expect(sudokuSolved(b.solution, b.n, b.boxR, b.boxC), isTrue, reason: 'level $l');
      for (var i = 0; i < b.givens.length; i++) {
        expect(b.givens[i] == 0 || b.givens[i] == b.solution[i], isTrue);
      }
      expect(sudokuConflicts(b.givens, b.n, b.boxR, b.boxC), isEmpty);
      expect(countSudokuSolutions(b.givens, b.n, b.boxR, b.boxC), 1, reason: 'level $l');
      expect(b.par, b.emptyCount);
      expect(b.emptyCount, greaterThan(0));
    }
  });

  test('given counts fall with level and plateau', () {
    int givens(int l) => generateSudoku(l, puzzleSeed('sudoku', l)).givens.where((v) => v != 0).length;
    expect(sudokuTargetGivens(1), 10);
    expect(sudokuTargetGivens(12), 6);
    expect(sudokuTargetGivens(13), 24);
    expect(sudokuTargetGivens(30), 14);
    expect(sudokuTargetGivens(60), 14);
    expect(givens(1), 10);
    expect(givens(40), lessThan(givens(13)));
  });

  test('deterministic', () {
    final a = generateSudoku(17, 12345), b = generateSudoku(17, 12345);
    expect(a.solution, b.solution);
    expect(a.givens, b.givens);
    expect(generateSudoku(17, 999).solution, isNot(a.solution));
  });

  test('conflicts and win detection', () {
    final b = generateSudoku(1, 7);
    final g = List<int>.of(b.solution);
    expect(sudokuSolved(g, 4, 2, 2), isTrue);
    g[0] = g[1]; // repeat in row 0
    expect(sudokuConflicts(g, 4, 2, 2), containsAll([0, 1]));
    expect(sudokuSolved(g, 4, 2, 2), isFalse);
    final h = List<int>.of(b.solution)..[5] = 0;
    expect(sudokuConflicts(h, 4, 2, 2), isEmpty);
    expect(sudokuSolved(h, 4, 2, 2), isFalse);
  });

  test('hint picks an empty cell and never a given', () {
    final b = generateSudoku(20, 5);
    final t = sudokuHintCell(b, b.givens)!;
    expect(b.givens[t], 0);
    expect(sudokuHintCell(b, b.solution), isNull);
  });
}
