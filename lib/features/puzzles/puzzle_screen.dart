import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/profile.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'puzzle_levels_sheet.dart';
import 'puzzle_registry.dart';
import 'puzzle_run.dart';

/// Route `/puzzle/:id?level=N`: one puzzle, level after level, in place (the route stack does not grow).
class PuzzleScreen extends ConsumerStatefulWidget {
  const PuzzleScreen({super.key, required this.puzzleId, this.level});
  final String puzzleId;

  /// Defaults to the puzzle's current level (the first one without stars).
  final int? level;

  @override
  ConsumerState<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends ConsumerState<PuzzleScreen> {
  late int _level = (widget.level ?? 0) >= 1 ? widget.level! : nextLevelOf(ref.read(profileProvider), widget.puzzleId);

  void _leave() {
    final nav = Navigator.of(context);
    nav.canPop() ? nav.pop() : GoRouter.maybeOf(context)?.go('/');
  }

  Future<void> _levels() async {
    final l = await showPuzzleLevels(context, widget.puzzleId);
    if (l != null && mounted) setState(() => _level = l);
  }

  @override
  Widget build(BuildContext context) {
    if (puzzleById(widget.puzzleId) == null) {
      return AppScaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            children: [
              const PageHeader(title: 'Puzzles'),
              const Spacer(),
              Text('That puzzle is not here', style: context.text.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: AppSpace.sm),
              Text(
                'The link may be old. The Arcade has every puzzle.',
                style: context.text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.lg),
              ChunkyButton(label: 'Back', onPressed: _leave),
              const Spacer(),
            ],
          ),
        ),
      );
    }
    return AppScaffold(
      body: PuzzleRun(
        // A new key per level: a fresh board, controller and win state.
        key: ValueKey('${widget.puzzleId}#$_level'),
        puzzleId: widget.puzzleId,
        level: _level,
        onNext: () => setState(() => _level++),
        onLevels: _levels,
        onLeave: _leave,
      ),
    );
  }
}
