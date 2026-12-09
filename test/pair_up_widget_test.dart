import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/core/theme.dart';
import 'package:investor_game/features/puzzles/pair_up/pair_up_data.dart';
import 'package:investor_game/features/puzzles/pair_up/pair_up_logic.dart';
import 'package:investor_game/features/puzzles/pair_up/pair_up_puzzle.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

void main() {
  testWidgets('plays a level to the end and reports once; hint, restart and tiny screen work', (t) async {
    t.view.physicalSize = const Size(360, 400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final ctl = PuzzleController();
    final outcomes = <PuzzleOutcome>[];
    final level = PuzzleLevel(puzzleId: 'pair_up', level: 1, controller: ctl, onSolved: outcomes.add);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 400), textScaler: TextScaler.linear(1.3)),
          child: Scaffold(body: PairUpPuzzle(level: level)),
        ),
      ),
    );
    await t.runAsync(() => loadPairs());
    await t.pump();
    expect(t.takeException(), isNull);
    expect(ctl.canUndo.value, isFalse);

    final pairs = pickPairs(await t.runAsync(loadPairs) as List<PairData>, 1);
    List<PairCard> deck() => buildDeck(pairs, level.seed, 0);
    Future<void> tap(int i) async {
      await t.tapAt(t.getCenter(find.byKey(ValueKey('card-$i'))));
      await t.pump(const Duration(milliseconds: 400));
    }

    ctl.hint();
    await t.pump(const Duration(milliseconds: 1300));
    final d = deck();
    // a miss costs a move and flips back
    await tap(0);
    await tap(d.indexWhere((c) => c.pair != d[0].pair));
    expect(ctl.moves.value, 1);
    await t.pump(const Duration(milliseconds: 800));
    // restart reshuffles and resets moves
    ctl.restart();
    await t.pump();
    expect(ctl.moves.value, 0);
    final d2 = buildDeck(pairs, level.seed, 1);
    for (var p = 0; p < pairs.length; p++) {
      for (final c in d2.where((c) => c.pair == p)) {
        await tap(d2.indexOf(c));
      }
    }
    expect(outcomes, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(outcomes.length, 1);
    expect(outcomes.single.moves, 3);
    expect(outcomes.single.par, 5);
    expect(outcomes.single.stars, 3);
    ctl.dispose();
  });
}
