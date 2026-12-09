import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/profile.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'puzzle_registry.dart';
import 'puzzle_run.dart';

/// Opens the level picker for [puzzleId]. Gives the chosen level, or null when dismissed.
Future<int?> showPuzzleLevels(BuildContext context, String puzzleId) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpace.radius)),
    side: BorderSide(color: AppColors.ink, width: AppSpace.outline),
  ),
  builder: (_) => PuzzleLevelsSheet(puzzleId: puzzleId),
);

/// A grid of level chips: cleared levels and the current one can be played, later ones show a padlock.
class PuzzleLevelsSheet extends ConsumerWidget {
  const PuzzleLevelsSheet({super.key, required this.puzzleId});
  final String puzzleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    final spec = puzzleById(puzzleId)!;
    final current = nextLevelOf(p, puzzleId);
    // Show a few locked levels ahead, rounded up to a full row.
    final shown = ((current + 5 + 4) ~/ 5) * 5;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${spec.title} levels', style: context.text.headlineSmall),
              Text('${totalStarsOf(p, puzzleId)} stars so far', style: context.text.bodyMedium),
              const SizedBox(height: AppSpace.md),
              Flexible(
                child: GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: 5,
                  mainAxisSpacing: AppSpace.sm,
                  crossAxisSpacing: AppSpace.sm,
                  childAspectRatio: 0.8,
                  children: [
                    for (var l = 1; l <= shown; l++)
                      _LevelChip(
                        level: l,
                        stars: starsOf(p, puzzleId, l),
                        current: l == current,
                        color: spec.color,
                        onTap: l <= current ? () => Navigator.of(context).pop(l) : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.stars,
    required this.current,
    required this.color,
    required this.onTap,
  });
  final int level, stars;
  final bool current;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final locked = onTap == null;
    return Pressable(
      label: locked ? 'Level $level, locked' : 'Level $level, $stars stars',
      onTap: onTap,
      builder: (_, down) => Container(
        margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 0 : 3),
        padding: const EdgeInsets.all(4),
        decoration: pieceDecoration(
          fill: locked ? AppColors.paperDeep : (current ? color : AppColors.card),
          radius: 12,
          depth: down || locked ? 0 : 3,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (locked)
                const Icon(Icons.lock_rounded, color: AppColors.inkDim, size: 22)
              else
                Text(
                  '$level',
                  style: context.text.titleLarge!.copyWith(color: current ? AppColors.on(color) : AppColors.ink),
                ),
              const SizedBox(height: 2),
              locked ? Text('$level', style: context.text.labelSmall) : StarRow(stars: stars, size: 13),
            ],
          ),
        ),
      ),
    );
  }
}
