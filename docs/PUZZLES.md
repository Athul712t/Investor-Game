# Level puzzles: shared spec for all agents

Games where **every level can be won**: no lives, no timers that end the level, no game over. The player always finishes and moves to the next level. Each level takes about 30 to 90 seconds (never more than 2 minutes for an average player).

## Contract (already in `main`, do not change it)
- `lib/features/puzzles/puzzle_types.dart`: `PuzzleLevel` (puzzleId, `level` 1-based, `controller`, `onSolved`, `active`, `seed`), `PuzzleController` (`moves`, `canUndo`, callbacks `onUndo/onHint/onRestart` your widget sets in `initState`), `PuzzleOutcome(moves, par)` with `stars` (3 at or under par, 2 up to 1.5x par, else 1; hints and undo never cost stars), `puzzleSeed`.
- `lib/features/puzzles/puzzle_registry.dart`: the six `PuzzleSpec`s (`coin_sort`, `unblock`, `link_dots`, `sudoku`, `nonogram`, `pair_up`); each has a placeholder widget in its own folder `lib/features/puzzles/<id>/<id>_puzzle.dart`. Replace your placeholder, **keep the class name and the `const X({super.key, required PuzzleLevel level})` constructor**.
- Dev route `/puzzle-sandbox/<id>/<level>` (lib/features/puzzles/puzzle_sandbox.dart) shows your puzzle with Undo, Hint, Restart and the result line. Use it for screenshots: `node tool/shot.mjs <out> '/#/puzzle-sandbox/coin_sort/3' <taps>`.
- The shared screen (another agent builds it, around your widget) provides: header with title, level and a Moves counter (from `controller.moves`), the bottom bar with Undo, Hint and Restart (calling your callbacks), the win screen with stars and rewards, level progress and the reel card. **Your widget draws only the board** and must not show its own win screen, title or buttons.

## What every puzzle must do
- Fill the space it is given (use `LayoutBuilder`); the board area is at least 360 x 400 logical px at the smallest, text scale up to 1.3, never overflow, never scroll.
- Be deterministic: the same `level.seed` and `level.level` always build the same board. Generation must **guarantee a solution**; unit-test that for levels 1 to 60 (a solver, or by-construction proof).
- Difficulty: levels 1 to 5 are almost trivial and teach the mechanic; difficulty then rises gently and plateaus around level 30 (after that vary the board but do not get harder). A level never takes an average player more than 2 minutes.
- `controller.moves` counts the player's moves (you define what a move is; say so in a code comment). `controller.canUndo` is true when there is something to undo. Undo is unlimited and free. Hint highlights one good next action and never solves the whole level. Restart resets the board to the start (moves back to 0).
- Call `level.onSolved(PuzzleOutcome(moves: ..., par: ...))` exactly once when solved, after a short (about 400 ms) satisfying completion animation (the board lights up, pieces settle). `par` should be reachable by a good player (for a search-based puzzle use the optimal or near-optimal count; otherwise a fair estimate).
- Feel: pieces press and move with springs (critically damped), nothing teleports, everything responds on touch-down. Sound via `Sound.play(Sfx.tick/merge/coin/perfect)` on the same frame as the event and `Haptics.light()/select()` (both rate limited). Honour `context.reduceMotion`. While `level.active` is false run no animations or timers.
- Look: Bazaar Board style (docs/DESIGN.md): solid colours, ink outlines, hard shadows, no gradients, no blur, no translucency, no violet. Paint with `CustomPainter` or small widgets, no image assets. Emoji only as content, never as chrome.
- Performance (a real slowdown was found earlier): reuse `Paint` objects, cache `TextPainter`s, no `MaskFilter.blur`, `saveLayer` or `Path.combine` in paint code, no per-frame allocation, no repeating animation while idle, rebuild only what changed.
- Accessibility: tap targets at least 44px where the board allows, `Semantics` labels on interactive cells or pieces.
- Tests (plain Dart for the generator and rules, widget tests for the board): generator solvable for levels 1 to 60 and deterministic; rules (valid moves, win detection); the widget calls `onSolved` once with a sensible outcome when driven to a solved state; undo, restart and hint behave; renders at 360 x 400 with text scale 1.3 without overflow.
- Commit messages end with exactly these two lines:
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_017ZwEWa73h2aZwbiYtmSB7C`
