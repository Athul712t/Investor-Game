import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/core/theme.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_levels.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_logic.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_puzzle.dart';

void main() {
  const level = 2;
  final lv = UnblockLevel.forLevel(level, puzzleSeed('unblock', level));

  Future<(PuzzleController, List<PuzzleOutcome>, Offset)> pump(WidgetTester t, {double scale = 1}) async {
    await t.runAsync(UnblockLevels.load); // the board builds from the precomputed asset
    final ctl = PuzzleController();
    final out = <PuzzleOutcome>[];
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 400,
                child: UnblockPuzzle(
                  level: PuzzleLevel(puzzleId: 'unblock', level: level, controller: ctl, onSolved: out.add),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return (ctl, out, t.getTopLeft(find.byType(UnblockPuzzle)));
  }

  // Board geometry for a 360 x 400 area: 316 px board, 22 px side padding.
  const cell = 316 / 6;
  Offset centre(Offset tl, int i, int pos) {
    final b = lv.blocks[i];
    final along = (pos + b.len / 2) * cell;
    final lane = (b.lane + 0.5) * cell;
    return tl + const Offset(22, 42) + (b.horizontal ? Offset(along, lane) : Offset(lane, along));
  }

  Future<void> slide(WidgetTester t, Offset tl, List<int> pos, int i, int to) async {
    final d = (to - pos[i]) * cell;
    await t.dragFrom(centre(tl, i, pos[i]), lv.blocks[i].horizontal ? Offset(d, 0) : Offset(0, d));
    await t.pump(const Duration(milliseconds: 400));
    pos[i] = to;
  }

  testWidgets('drags to solve: counts moves, calls onSolved once', (t) async {
    final (ctl, out, tl) = await pump(t);
    final pos = List.of(lv.start);
    for (final (i, to) in solve(lv.blocks, lv.start)!) {
      await slide(t, tl, pos, i, to);
    }
    expect(ctl.moves.value, lv.par);
    await t.pump(const Duration(seconds: 2));
    expect(out.length, 1);
    expect(out.single.moves, lv.par);
    expect(out.single.par, lv.par);
  });

  testWidgets('undo, restart and hint', (t) async {
    final (ctl, out, tl) = await pump(t);
    expect(ctl.canUndo.value, isFalse);
    final first = solve(lv.blocks, lv.start)!.first;
    final pos = List.of(lv.start);
    await slide(t, tl, pos, first.$1, first.$2);
    expect(ctl.moves.value, 1);
    expect(ctl.canUndo.value, isTrue);
    ctl.undo();
    await t.pump(const Duration(milliseconds: 400));
    expect(ctl.moves.value, 0);
    expect(ctl.canUndo.value, isFalse);
    // dragging out and back to the start cell counts as zero
    final horizontal = lv.blocks[first.$1].horizontal;
    final d = (first.$2 - lv.start[first.$1]) * cell;
    final g = await t.startGesture(centre(tl, first.$1, lv.start[first.$1]));
    await g.moveBy(horizontal ? Offset(d, 0) : Offset(0, d));
    await g.moveBy(horizontal ? Offset(-d, 0) : Offset(0, -d));
    await g.up();
    await t.pump(const Duration(milliseconds: 400));
    expect(ctl.moves.value, 0);
    ctl.hint();
    await t.pump();
    expect(find.text('No hint for this board. Try a move!'), findsNothing);
    pos[first.$1] = lv.start[first.$1];
    await slide(t, tl, pos, first.$1, first.$2);
    ctl.restart();
    await t.pump(const Duration(milliseconds: 400));
    expect(ctl.moves.value, 0);
    expect(out, isEmpty);
  });

  testWidgets('renders at text scale 1.3 without overflow', (t) async {
    await pump(t, scale: 1.3);
    expect(t.takeException(), isNull);
  });
}
