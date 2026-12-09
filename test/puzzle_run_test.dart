import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:investor_game/core/profile.dart';
import 'package:investor_game/core/theme.dart';
import 'package:investor_game/features/home_hub/board_tile.dart';
import 'package:investor_game/features/puzzles/puzzle_levels_sheet.dart';
import 'package:investor_game/features/puzzles/puzzle_registry.dart';
import 'package:investor_game/features/puzzles/puzzle_run.dart';
import 'package:investor_game/features/puzzles/puzzle_screen.dart';
import 'package:investor_game/features/puzzles/puzzle_shelf.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/reel/cards/game_card.dart';
import 'package:investor_game/features/reel/reel_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in puzzle (the real ones are swapped in by other work): Solve reports 7 moves at par 5 (2 stars).
class _Fake extends StatefulWidget {
  const _Fake(this.level);
  final PuzzleLevel level;
  @override
  State<_Fake> createState() => _FakeState();
}

PuzzleLevel? lastLevel;
int undos = 0, hints = 0, restarts = 0;

class _FakeState extends State<_Fake> {
  @override
  void initState() {
    super.initState();
    final c = widget.level.controller;
    c.onUndo = () => undos++;
    c.onHint = () => hints++;
    c.onRestart = () => restarts++;
  }

  @override
  Widget build(BuildContext context) {
    lastLevel = widget.level;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Fake level ${widget.level.level}'),
          TextButton(
            onPressed: () => widget.level.onSolved(const PuzzleOutcome(moves: 7, par: 5)),
            child: const Text('Solve'),
          ),
        ],
      ),
    );
  }
}

final fakeSpec = PuzzleSpec(
  id: 'fake',
  title: 'Fake Puzzle',
  tagline: 't',
  howTo: 'h',
  emoji: '🧪',
  color: AppColors.teal,
  build: (l) => _Fake(l),
);

Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Widget home, {
  String profile = '{"name":"A"}',
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'profile_v1': profile});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump();
  return container;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Finder winStars() => find.descendant(
  of: find.ancestor(of: find.text('Level 1 cleared!'), matching: find.byType(Column)).first,
  matching: find.byWidgetPredicate((w) => w is StarShape && w.filled),
);

void main() {
  setUp(() {
    puzzles.add(fakeSpec);
    undos = hints = restarts = 0;
  });
  tearDown(() => puzzles.remove(fakeSpec));

  testWidgets('win overlay shows stars, moves and rewards; Next level advances in place', (tester) async {
    final c = await pumpApp(tester, const PuzzleScreen(puzzleId: 'fake'));
    expect(find.text('Fake Puzzle'), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    await tester.tap(find.text('Solve'));
    await settle(tester);
    expect(find.text('Level 1 cleared!'), findsOneWidget);
    expect(winStars(), findsNWidgets(2));
    expect(find.text('7 moves  ·  par 5'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget); // 6 + 2 per star
    expect(find.text('+8 XP'), findsOneWidget);
    expect(c.read(profileProvider).puzzleStars['fake'], [2]);

    await tester.tap(find.text('Next level'));
    await settle(tester);
    expect(find.text('Level 1 cleared!'), findsNothing);
    expect(find.text('Fake level 2'), findsOneWidget);
    expect(find.text('Level 2'), findsOneWidget);
    expect(lastLevel!.controller.moves.value, 0, reason: 'a fresh controller per level');
  });

  testWidgets('replay pays only XP; screen opens at the current level by default', (tester) async {
    await pumpApp(tester, const PuzzleScreen(puzzleId: 'fake'), profile: '{"name":"A","puzzleStars":{"fake":[3]}}');
    expect(find.text('Fake level 2'), findsOneWidget);
    await pumpApp(
      tester,
      const PuzzleScreen(key: ValueKey(1), puzzleId: 'fake', level: 1),
      profile: '{"name":"A","puzzleStars":{"fake":[3]}}',
    );
    await tester.tap(find.text('Solve'));
    await settle(tester);
    expect(find.text('+2 XP'), findsOneWidget);
    expect(find.text('Replay: best stars kept'), findsOneWidget);
  });

  testWidgets('Undo follows canUndo; Hint and Restart call the puzzle', (tester) async {
    await pumpApp(tester, const PuzzleScreen(puzzleId: 'fake'));
    await tester.tap(find.text('Undo'));
    expect(undos, 0, reason: 'disabled while there is nothing to undo');
    lastLevel!.controller.canUndo.value = true;
    await tester.pump();
    await tester.tap(find.text('Undo'));
    expect(undos, 1);
    await tester.tap(find.text('Hint'));
    await tester.tap(find.text('Restart'));
    expect((hints, restarts), (1, 1));
    lastLevel!.controller.moves.value = 4;
    await tester.pump();
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('levels sheet: cleared and current levels load, later ones are locked', (tester) async {
    await pumpApp(tester, const PuzzleScreen(puzzleId: 'fake'), profile: '{"name":"A","puzzleStars":{"fake":[3,2]}}');
    expect(find.text('Fake level 3'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    final sheet = find.byType(PuzzleLevelsSheet);
    expect(sheet, findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.byIcon(Icons.lock_rounded)), findsWidgets);
    await tester.tap(find.descendant(of: sheet, matching: find.text('5')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget, reason: 'a locked chip does nothing');
    await tester.tap(find.descendant(of: sheet, matching: find.text('2')));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(find.text('Fake level 2'), findsOneWidget);
  });

  testWidgets('unknown puzzle id shows a friendly message', (tester) async {
    await pumpApp(tester, const PuzzleScreen(puzzleId: 'nope'));
    expect(find.text('That puzzle is not here'), findsOneWidget);
  });

  testWidgets('arcade shelf shows the six puzzles and opens one', (tester) async {
    puzzles.remove(fakeSpec);
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'profile_v1': '{"name":"A","puzzleStars":{"sudoku":[3,3,1]}}'});
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: PuzzleShelf())),
        ),
        GoRoute(path: '/puzzle/:id', builder: (_, s) => Text('opened ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
      ),
    );
    await settle(tester);
    expect(find.byType(BoardTile), findsNWidgets(6));
    expect(find.text('Level 4'), findsOneWidget); // sudoku: three cleared
    expect(find.text('7'), findsOneWidget); // its stars
    await tester.tap(find.text('Mini Sudoku'));
    await tester.pumpAndSettle();
    expect(find.text('opened sudoku'), findsOneWidget);
  });

  group('reel card', () {
    Future<(ProviderContainer, List<bool>, void Function())> pumpCard(WidgetTester tester) async {
      final done = <bool>[];
      var active = false;
      late StateSetter set;
      final c = await pumpApp(
        tester,
        Scaffold(
          body: StatefulBuilder(
            builder: (_, s) {
              set = s;
              return GameCard(
                item: const ReelGame('fake', 0),
                active: active,
                onDone: ({required correct}) => done.add(correct),
              );
            },
          ),
        ),
      );
      return (c, done, () => set(() => active = true));
    }

    testWidgets('inactive builds nothing; solving calls onDone once', (tester) async {
      final (c, done, activate) = await pumpCard(tester);
      expect(find.text('Fake level 1'), findsNothing);
      activate();
      await tester.pump();
      expect(find.text('Fake level 1'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      await tester.tap(find.text('Solve'));
      await tester.tap(find.text('Solve'), warnIfMissed: false);
      await settle(tester);
      expect(done, [true]);
      expect(find.text('Swipe up for the next card'), findsOneWidget);
      expect(find.text('Next level'), findsNothing);
      expect(find.text('Level 1'), findsOneWidget, reason: 'the card keeps its level after clearing it');
      expect(c.read(profileProvider).puzzleStars['fake'], [2]);
    });

    testWidgets('Skip appears only after 120 s and ends the card without rewards', (tester) async {
      final (c, done, activate) = await pumpCard(tester);
      await tester.pump(const Duration(seconds: 200));
      activate();
      await tester.pump();
      expect(find.text('Skip'), findsNothing, reason: 'the clock starts when the card is active');
      await tester.pump(const Duration(seconds: 119));
      expect(find.text('Skip'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Skip'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(done, [true]);
      expect(find.text('Skipped'), findsOneWidget);
      final p = c.read(profileProvider);
      expect((p.coins, p.xp, p.puzzleStars['fake']), (0, 0, null));
    });
  });

  group('360x640 at text scale 1.3', () {
    testWidgets('puzzle screen and win overlay do not overflow', (tester) async {
      await pumpApp(tester, const PuzzleScreen(puzzleId: 'fake'), size: const Size(360, 640), textScale: 1.3);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Solve'));
      await settle(tester);
      expect(find.text('Level 1 cleared!'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('shelf does not overflow', (tester) async {
      puzzles.remove(fakeSpec);
      await pumpApp(
        tester,
        const Scaffold(body: SingleChildScrollView(child: PuzzleShelf())),
        size: const Size(360, 640),
        textScale: 1.3,
        profile: '{"name":"A","puzzleStars":{"unblock":[3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3]}}',
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
