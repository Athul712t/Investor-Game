import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/core/theme.dart';
import 'package:investor_game/features/puzzles/nonogram/nonogram_logic.dart';
import 'package:investor_game/features/puzzles/nonogram/nonogram_puzzle.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

Future<PuzzleController> _pump(WidgetTester t, int level, List<PuzzleOutcome> out) async {
  final ctl = PuzzleController();
  await t.binding.setSurfaceSize(const Size(360, 400));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 400), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(
          body: NonogramPuzzle(
            level: PuzzleLevel(puzzleId: 'nonogram', level: level, controller: ctl, onSolved: out.add),
          ),
        ),
      ),
    ),
  );
  return ctl;
}

/// Taps the centre of cell [i], using the painted board's geometry (board is centred, clues take the top-left).
Offset _cellCentre(WidgetTester t, NonogramData d, int i) {
  final box = t.getRect(find.byType(CustomPaint).last);
  // The cell size and clue band are private; recover them from the board size: size = clue + cell * n + depth.
  final n = d.n;
  final cell = _cell(box.size, n);
  final clue = box.size.width - AppSpace.depth - cell * n;
  final clueH = box.size.height - AppSpace.depth - cell * n;
  return box.topLeft + Offset(clue + (i % n + 0.5) * cell, clueH + (i ~/ n + 0.5) * cell);
}

// Cell sizes are integers; pick the one consistent with both clue bands being small and positive.
double _cell(Size s, int n) {
  for (var c = 60.0; c >= 20; c--) {
    final w = s.width - AppSpace.depth - c * n, h = s.height - AppSpace.depth - c * n;
    if (w > 4 && w < 140 && h > 4 && h < 140) return c;
  }
  return 20;
}

void main() {
  testWidgets('renders 10x10 at 360x400 with text scale 1.3 without overflow', (t) async {
    await _pump(t, 30, []);
    expect(tester(t), isNull);
    final r = t.getRect(find.byType(CustomPaint).last);
    expect(r.width, lessThanOrEqualTo(360));
    expect(r.height, lessThanOrEqualTo(400));
    expect(_cell(r.size, 10), greaterThanOrEqualTo(24));
  });

  testWidgets('tapping the picture solves once; undo and restart behave', (t) async {
    final out = <PuzzleOutcome>[];
    final ctl = await _pump(t, 2, out);
    final d = NonogramData.generate(2, puzzleSeed('nonogram', 2));
    final cells = [
      for (var i = 0; i < d.n * d.n; i++)
        if (d.picture[i]) i,
    ];

    await t.tapAt(_cellCentre(t, d, cells[0]));
    await t.pump();
    expect(ctl.moves.value, 1);
    expect(ctl.canUndo.value, isTrue);
    ctl.undo();
    expect(ctl.moves.value, 0);
    expect(ctl.canUndo.value, isFalse);

    // A second hint action after a stroke is free and does not count as a move.
    await t.tapAt(_cellCentre(t, d, cells[0]));
    ctl.hint();
    expect(ctl.moves.value, 1);
    ctl.restart();
    expect(ctl.moves.value, 0);

    for (final i in cells) {
      await t.tapAt(_cellCentre(t, d, i));
      await t.pump();
    }
    expect(ctl.moves.value, cells.length);
    await t.pump(const Duration(seconds: 2));
    expect(out, hasLength(1));
    expect(out.single.par, d.par);
    expect(out.single.stars, 3);
  });
}

Object? tester(WidgetTester t) => t.takeException();
