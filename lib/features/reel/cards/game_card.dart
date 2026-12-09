import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/profile.dart';
import '../../games/_shared/game_run.dart';
import '../../puzzles/puzzle_registry.dart';
import '../../puzzles/puzzle_run.dart';
import '../reel_item.dart';

/// One game run (or one puzzle level) in the reel. Unlocks scrolling once the run reaches its results.
class GameCard extends ConsumerStatefulWidget {
  const GameCard({super.key, required this.item, required this.active, required this.onDone});
  final ReelGame item;

  /// True only while this card is the one on screen. Do nothing heavy until then.
  final bool active;

  /// Call exactly once when the player may scroll on.
  final ReelDone onDone;

  @override
  ConsumerState<GameCard> createState() => _GameCardState();
}

class _GameCardState extends ConsumerState<GameCard> {
  bool _done = false;
  int? _puzzleLevel; // fixed when the card is first built, so clearing it does not move the card on

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone(correct: true);
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = puzzleById(widget.item.gameId);
    if (puzzle != null) {
      // A level cannot be lost, so PuzzleRun offers Skip after a while; a skip also ends the card.
      return PuzzleRun(
        puzzleId: puzzle.id,
        level: _puzzleLevel ??= nextLevelOf(ref.read(profileProvider), puzzle.id),
        reel: true,
        active: widget.active,
        onFinished: (_) => _finish(),
      );
    }
    return GameRun(
      gameId: widget.item.gameId,
      reel: true,
      // "Games only" means no learning anywhere, including the quiz chip inside the run.
      chips: ref.watch(profileProvider.select((p) => p.reelMix)) != 0,
      active: widget.active,
      onFinished: (_) => _finish(),
    );
  }
}
