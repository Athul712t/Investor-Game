import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/core/profile.dart';
import 'package:investor_game/core/progress.dart';
import 'package:investor_game/features/puzzles/puzzle_run.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> containerWith([String profile = '{"name":"A"}']) async {
  SharedPreferences.setMockInitialValues({'profile_v1': profile});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('first clear pays coins and XP, a replay pays 2 XP and keeps the best stars', () async {
    final c = await containerWith();
    final ctl = c.read(profileProvider.notifier);
    expect(ctl.recordPuzzle('coin_sort', 1, 2), (coins: 10, xp: 8));
    var p = c.read(profileProvider);
    expect((p.coins, p.xp), (10, 8));
    expect(p.puzzleStars['coin_sort'], [2]);

    expect(ctl.recordPuzzle('coin_sort', 1, 1), (coins: 0, xp: 2));
    expect(c.read(profileProvider).puzzleStars['coin_sort'], [2], reason: 'a worse replay keeps the max');
    expect(ctl.recordPuzzle('coin_sort', 1, 3), (coins: 0, xp: 2), reason: 'no farming on replays');
    p = c.read(profileProvider);
    expect(p.puzzleStars['coin_sort'], [3]);
    expect((p.coins, p.xp), (10, 12));
  });

  test('clearing a later level grows the list with zeros and pays as a first clear', () async {
    final c = await containerWith();
    final ctl = c.read(profileProvider.notifier);
    expect(ctl.recordPuzzle('sudoku', 4, 3), (coins: 12, xp: 8));
    expect(c.read(profileProvider).puzzleStars['sudoku'], [0, 0, 0, 3]);
    expect(nextLevelOf(c.read(profileProvider), 'sudoku'), 1);
  });

  test('current level is the first one without stars', () async {
    final c = await containerWith('{"name":"A","puzzleStars":{"unblock":[3,1,0,2],"pair_up":[1,2]}}');
    final p = c.read(profileProvider);
    expect(nextLevelOf(p, 'unblock'), 3);
    expect(nextLevelOf(p, 'pair_up'), 3);
    expect(nextLevelOf(p, 'nonogram'), 1);
    expect(starsOf(p, 'unblock', 4), 2);
    expect(starsOf(p, 'unblock', 9), 0);
    expect(totalStarsOf(p, 'unblock'), 6);
  });

  test('a clear counts as a game for quests and a new highest level as a best', () async {
    final c = await containerWith();
    final ctl = c.read(profileProvider.notifier);
    DayStats today() => DayStats.of(c.read(profileProvider).dayStats, dayKey(DateTime.now()));
    ctl.recordPuzzle('link_dots', 1, 3);
    expect((today().games, today().bests), (1, 1));
    expect(today().gameIds, {'link_dots'});
    ctl.recordPuzzle('link_dots', 2, 3);
    expect((today().games, today().bests), (2, 2));
    ctl.recordPuzzle('link_dots', 1, 3); // replay of a lower level: a game, not a best
    expect((today().games, today().bests), (3, 2));
    expect(c.read(profileProvider).highScores['link_dots'], 2);
  });
}
