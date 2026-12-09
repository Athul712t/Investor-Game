import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/core/theme.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/sudoku/sudoku_logic.dart';
import 'package:investor_game/features/puzzles/sudoku/sudoku_puzzle.dart';

void main() {
  Future<(PuzzleController, List<PuzzleOutcome>)> pump(WidgetTester t, int level) async {
    final c = PuzzleController(), out = <PuzzleOutcome>[];
    await t.binding.setSurfaceSize(const Size(360, 400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(360, 400), textScaler: TextScaler.linear(1.3)),
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 400,
              child: SudokuPuzzle(
                level: PuzzleLevel(puzzleId: 'sudoku', level: level, controller: c, onSolved: out.add),
              ),
            ),
          ),
        ),
      ),
    );
    return (c, out);
  }

  testWidgets('renders 6x6 at 360x400 scale 1.3 without overflow', (t) async {
    await pump(t, 13);
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
  });

  testWidgets('solving by tapping reports once; hint fills one cell; undo and restart work', (t) async {
    final (c, out) = await pump(t, 1);
    final b = generateSudoku(1, puzzleSeed('sudoku', 1));
    final empties = [
      for (var i = 0; i < 16; i++)
        if (b.givens[i] == 0) i,
    ];

    Future<void> fill(int i) async {
      await t.tap(find.bySemanticsLabel(RegExp('^Row ${i ~/ 4 + 1}, column ${i % 4 + 1},')));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Place ${const ['coin', 'bar', 'gem', 'bag'][b.solution[i] - 1]}'));
      await t.pump();
    }

    c.hint(); // first call only highlights
    await t.pump();
    expect(c.canUndo.value, isFalse);
    c.hint(); // second call fills one cell, not counted as a move
    await t.pump();
    expect(c.moves.value, 0);
    expect(c.canUndo.value, isTrue);
    c.undo();
    await t.pump();
    expect(c.canUndo.value, isFalse);

    await fill(empties.first);
    expect(c.moves.value, 1);
    c.restart();
    await t.pump();
    expect(c.moves.value, 0);

    for (final i in empties) {
      await fill(i);
    }
    expect(c.moves.value, empties.length);
    await t.pump(const Duration(milliseconds: 600));
    expect(out, hasLength(1));
    expect(out.single.par, empties.length);
    expect(out.single.stars, 3);
  });
}
