import 'package:flutter/material.dart';

/// Lets the shared puzzle screen drive a puzzle's Undo, Hint and Restart buttons and read its move count.
/// The puzzle widget sets the three callbacks in `initState` and updates [moves] and [canUndo] as it plays.
class PuzzleController {
  final canUndo = ValueNotifier<bool>(false);
  final moves = ValueNotifier<int>(0);
  VoidCallback? onUndo, onHint, onRestart;

  void undo() => onUndo?.call();
  void hint() => onHint?.call();
  void restart() => onRestart?.call();

  void dispose() {
    canUndo.dispose();
    moves.dispose();
  }
}

/// What a solved level reports. [par] is the fewest (or a fair) number of moves for this level.
class PuzzleOutcome {
  const PuzzleOutcome({required this.moves, required this.par});
  final int moves, par;

  /// 3 stars at or under par, 2 up to 1.5x par, otherwise 1. Always at least one star.
  /// Hints and undo never cost stars.
  int get stars => moves <= par ? 3 : (moves <= (par * 1.5).ceil() ? 2 : 1);
}

/// Everything a puzzle needs to build one level.
class PuzzleLevel {
  const PuzzleLevel({
    required this.puzzleId,
    required this.level,
    required this.controller,
    required this.onSolved,
    this.active = true,
  });

  final String puzzleId;

  /// 1-based level number. Difficulty rises gently with it and plateaus around level 30.
  final int level;
  final PuzzleController controller;

  /// Call exactly once when the level is solved. The host shows the win screen.
  final void Function(PuzzleOutcome outcome) onSolved;

  /// False while the card is off screen or covered; do not run animations or timers.
  final bool active;

  /// Same puzzle and level always give the same board.
  int get seed => puzzleSeed(puzzleId, level);
}

/// Stable 32-bit seed from the puzzle id and level (FNV-1a), identical on every platform.
int puzzleSeed(String puzzleId, int level) {
  var h = 0x811c9dc5;
  for (final c in '$puzzleId#$level'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  return h;
}

typedef PuzzleBuilder = Widget Function(PuzzleLevel level);

class PuzzleSpec {
  const PuzzleSpec({
    required this.id,
    required this.title,
    required this.tagline,
    required this.howTo,
    required this.emoji,
    required this.color,
    required this.build,
  });

  final String id, title, tagline, howTo, emoji;
  final Color color;
  final PuzzleBuilder build;
}
