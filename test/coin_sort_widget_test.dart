import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/coin_sort/coin_sort_logic.dart';
import 'package:investor_game/features/puzzles/coin_sort/coin_sort_puzzle.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

void main() {
  Future<(PuzzleController, List<PuzzleOutcome>)> boot(WidgetTester t, int level, {double scale = 1}) async {
    final c = PuzzleController();
    final out = <PuzzleOutcome>[];
    addTearDown(c.dispose);
    await t.binding.setSurfaceSize(const Size(360, 400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 400), textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: CoinSortPuzzle(
              level: PuzzleLevel(puzzleId: 'coin_sort', level: level, controller: c, onSolved: out.add),
            ),
          ),
        ),
      ),
    );
    return (c, out);
  }

  Future<void> tapJar(WidgetTester t, int j) async {
    await t.tapAt(t.getCenter(find.byType(GestureDetector).at(j)).translate(0, 30));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 1200));
  }

  testWidgets('solves level 1 by following the solver; onSolved once; undo and restart', (t) async {
    final (c, out) = await boot(t, 1);
    final start = generateLevel(1, puzzleSeed('coin_sort', 1));
    final path = solve(start)!;
    expect(c.canUndo.value, isFalse);
    await tapJar(t, path.first.$1);
    await tapJar(t, path.first.$2);
    expect(c.moves.value, 1);
    expect(c.canUndo.value, isTrue);
    c.undo();
    await t.pump();
    expect(c.moves.value, 0);
    expect(c.canUndo.value, isFalse);
    for (final (a, b) in path) {
      await tapJar(t, a);
      await tapJar(t, b);
    }
    await t.pump(const Duration(seconds: 1));
    expect(out.length, 1);
    expect(out.single.moves, path.length);
    expect(out.single.stars, 3);
    await t.pump(const Duration(seconds: 2));
    expect(out.length, 1);
  });

  testWidgets('illegal tap does not count; hint and restart work; no overflow at text scale 1.3', (t) async {
    final (c, out) = await boot(t, 25, scale: 1.3);
    final start = generateLevel(25, puzzleSeed('coin_sort', 25));
    final bad = [
      for (var a = 0; a < start.length; a++)
        for (var b = 0; b < start.length; b++)
          if (a != b && start[a].isNotEmpty && !canPour(start, a, b)) (a, b),
    ].first;
    await tapJar(t, bad.$1);
    await tapJar(t, bad.$2);
    expect(c.moves.value, 0);
    c.hint();
    await t.pump();
    final h = hintMove(start)!;
    await tapJar(t, h.$1);
    await tapJar(t, h.$2);
    expect(c.moves.value, 1);
    c.restart();
    await t.pump();
    expect(c.moves.value, 0);
    expect(c.canUndo.value, isFalse);
    expect(out, isEmpty);
    expect(t.takeException(), isNull);
  });
}
