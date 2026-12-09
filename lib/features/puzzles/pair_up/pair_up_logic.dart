import 'dart:math';

class PairData {
  const PairData(this.term, this.meaning);
  final String term, meaning;
}

/// One card of the deck. [pair] is the index of its pair in the level's pair list.
class PairCard {
  const PairCard(this.pair, this.isTerm, this.text);
  final int pair;
  final bool isTerm;
  final String text;
}

/// Pairs on a level: 3 at level 1, one more every 2 levels, 8 at level 11, 10 from level 20.
int pairCountFor(int level) => level >= 20 ? 10 : min(8, 3 + (max(level, 1) - 1) ~/ 2);

/// Fair target in turns (one turn = two flips).
int parFor(int pairs) => (pairs * 3 + 1) ~/ 2;

/// Columns x rows that suit a portrait board for [pairs] pairs.
(int, int) gridFor(int pairs) {
  final cards = pairs * 2;
  final cols = switch (cards) {
    6 || 12 => 3,
    16 || 20 => 4,
    _ => 2,
  };
  return (cols, (cards / cols).ceil());
}

/// The level's pairs, taken in order from [all] and cycling, so earlier levels never reuse a pair until the list is used up.
List<PairData> pickPairs(List<PairData> all, int level) {
  var offset = 0;
  for (var l = 1; l < level; l++) {
    offset += pairCountFor(l);
  }
  final n = min(pairCountFor(level), all.length);
  return [for (var i = 0; i < n; i++) all[(offset + i) % all.length]];
}

/// Shuffled deck: for each pair a term card and a meaning card. New order per [restart].
List<PairCard> buildDeck(List<PairData> pairs, int seed, int restart) {
  final cards = [
    for (var i = 0; i < pairs.length; i++) ...[PairCard(i, true, pairs[i].term), PairCard(i, false, pairs[i].meaning)],
  ];
  return cards..shuffle(Random((seed ^ (restart * 7919)) & 0x7fffffff));
}

bool isMatch(PairCard a, PairCard b) => a.pair == b.pair && a.isTerm != b.isTerm;

enum FlipResult { ignored, first, match, mismatch }

/// Rules and state of one board. A move is one turn: two flips.
class PairUpBoard {
  PairUpBoard(this.cards);
  final List<PairCard> cards;
  final matched = <int>{};
  final selected = <int>[];
  int moves = 0;
  int _hints = 0;

  bool get solved => matched.length == cards.length;

  /// Two cards are face up and unresolved: wait for [unflip].
  bool get busy => selected.length >= 2;

  FlipResult flip(int i) {
    if (busy || matched.contains(i) || selected.contains(i)) return FlipResult.ignored;
    selected.add(i);
    if (selected.length == 1) return FlipResult.first;
    moves++;
    if (isMatch(cards[selected[0]], cards[i])) {
      matched.addAll(selected);
      selected.clear();
      return FlipResult.match;
    }
    return FlipResult.mismatch;
  }

  void unflip() => selected.clear();

  /// Card indexes of one unmatched pair (rotating through them), or empty when solved.
  List<int> nextHint() {
    final open = <int>{
      for (var i = 0; i < cards.length; i++)
        if (!matched.contains(i)) cards[i].pair,
    }.toList()..sort();
    if (open.isEmpty) return const [];
    final p = open[_hints++ % open.length];
    return [
      for (var i = 0; i < cards.length; i++)
        if (cards[i].pair == p) i,
    ];
  }
}
