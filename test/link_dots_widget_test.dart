import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/link_dots/link_dots_logic.dart';
import 'package:investor_game/features/puzzles/link_dots/link_dots_puzzle.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

void main() {
  testWidgets('drawing every solution path calls onSolved once; undo and hint work', (tester) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = PuzzleController();
    final outcomes = <PuzzleOutcome>[];
    final level = PuzzleLevel(puzzleId: 'link_dots', level: 1, controller: c, onSolved: outcomes.add);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 400), textScaler: TextScaler.linear(1.3)),
          child: Scaffold(body: LinkDotsPuzzle(level: level)),
        ),
      ),
    );
    final board = generateLinkDots(1, level.seed);
    final rect = tester.getRect(
      find.descendant(of: find.byType(LinkDotsPuzzle), matching: find.byType(CustomPaint)).last,
    );
    final cell = rect.width / board.n;
    Offset at(int i) => rect.topLeft + Offset((i % board.n + 0.5) * cell, (i ~/ board.n + 0.5) * cell);

    Future<void> draw(int pair) async {
      final p = board.solution[pair];
      final g = await tester.startGesture(at(p.first));
      for (final i in p.skip(1)) {
        await g.moveTo(at(i));
      }
      await g.up();
      await tester.pump();
    }

    await draw(0);
    expect(c.moves.value, 1);
    expect(c.canUndo.value, isTrue);
    c.undo();
    await tester.pump();
    expect(c.moves.value, 0);
    await draw(0);
    c.hint();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    for (var i = 1; i < board.pairs; i++) {
      await draw(i);
    }
    expect(outcomes, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    expect(outcomes.length, 1);
    expect(outcomes.single.moves, board.pairs);
    expect(outcomes.single.stars, 3);
    expect(tester.takeException(), isNull);
  });
}
