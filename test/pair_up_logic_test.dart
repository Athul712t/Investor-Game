import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/pair_up/pair_up_data.dart';
import 'package:investor_game/features/puzzles/pair_up/pair_up_logic.dart';

List<PairData> _data(int n) => [for (var i = 0; i < n; i++) PairData('T$i', 'meaning $i')];

class _Bundle extends CachingAssetBundle {
  _Bundle(this.text);
  final String? text;
  @override
  Future<ByteData> load(String key) async => throw Exception('no');
  @override
  Future<String> loadString(String key, {bool cache = true}) async => text ?? (throw Exception('missing'));
}

void main() {
  test('pair counts and par follow the level curve', () {
    expect([1, 2, 3, 4, 11, 12, 19, 20, 60].map(pairCountFor), [3, 3, 4, 4, 8, 8, 8, 10, 10]);
    expect(parFor(3), 5);
    expect(parFor(8), 12);
    expect(parFor(10), 15);
    expect(gridFor(3), (3, 2));
    expect(gridFor(8), (4, 4));
    expect(gridFor(10), (4, 5));
  });

  test('deck is deterministic, has both cards of every pair, restart reshuffles', () {
    for (var level = 1; level <= 60; level++) {
      final pairs = pickPairs(_data(60), level);
      final a = buildDeck(pairs, level * 31, 0), b = buildDeck(pairs, level * 31, 0);
      expect([for (final c in a) c.text], [for (final c in b) c.text]);
      for (var p = 0; p < pairs.length; p++) {
        final of = a.where((c) => c.pair == p).toList();
        expect(of.length, 2);
        expect(of.where((c) => c.isTerm).length, 1);
        expect(isMatch(of[0], of[1]), isTrue);
      }
    }
    final pairs = pickPairs(_data(60), 20);
    expect([for (final c in buildDeck(pairs, 5, 0)) c.text], isNot([for (final c in buildDeck(pairs, 5, 1)) c.text]));
  });

  test('only a term and its own meaning match', () {
    final deck = buildDeck(_data(4), 1, 0);
    for (final a in deck) {
      for (final b in deck) {
        expect(isMatch(a, b), a.pair == b.pair && a.isTerm != b.isTerm);
      }
    }
  });

  test('board counts turns, flips back on a miss, detects solved', () {
    final board = PairUpBoard(buildDeck(_data(3), 2, 0));
    int partner(int i) =>
        board.cards.indexWhere((c) => c.pair == board.cards[i].pair && c.isTerm != board.cards[i].isTerm);
    expect(board.flip(0), FlipResult.first);
    expect(board.flip(0), FlipResult.ignored);
    final wrong = board.cards.indexWhere((c) => c.pair != board.cards[0].pair);
    expect(board.flip(wrong), FlipResult.mismatch);
    expect(board.moves, 1);
    expect(board.flip(partner(0)), FlipResult.ignored); // busy until unflip
    board.unflip();
    for (var i = 0; i < board.cards.length; i++) {
      if (board.matched.contains(i)) continue;
      board.flip(i);
      expect(board.flip(partner(i)), FlipResult.match);
    }
    expect(board.solved, isTrue);
    expect(board.moves, 4);
  });

  test('hint returns two unmatched cards of one pair', () {
    final board = PairUpBoard(buildDeck(_data(3), 2, 0));
    final h = board.nextHint();
    expect(h.length, 2);
    expect(isMatch(board.cards[h[0]], board.cards[h[1]]), isTrue);
  });

  test('pair selection cycles and avoids reuse until exhausted', () {
    final all = _data(60);
    final seen = <String>{};
    for (var l = 1; l <= 8; l++) {
      for (final p in pickPairs(all, l)) {
        expect(seen.add(p.term), isTrue, reason: 'level $l reused ${p.term}');
      }
    }
    expect(pickPairs(_data(8), 20).length, 8); // never more pairs than data
    expect(pickPairs(_data(8), 6).map((p) => p.term).toSet().length, pairCountFor(6));
  });

  test('loader falls back when the asset is missing or broken', () async {
    expect(parsePairs('not json'), same(fallbackPairs));
    expect(parsePairs('{"pairs":[{"term":"A","meaning":"b"}]}'), same(fallbackPairs));
    expect(parsePairs(null), same(fallbackPairs));
    expect(
      parsePairs('{"pairs":[{"term":"A","meaning":"a"},{"term":"B","meaning":"b"},{"term":"C","meaning":"c"}]}').length,
      3,
    );
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await loadPairs(_Bundle(null)), same(fallbackPairs));
  });
}
