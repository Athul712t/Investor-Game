import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/profile.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../home_hub/board_tile.dart';
import 'puzzle_registry.dart';
import 'puzzle_run.dart';
import 'puzzle_types.dart';
import 'unblock/unblock_levels.dart';

/// Arcade section: the level puzzles as a 2-column grid of tiles. [popFrom] continues the page's PopIn stagger.
class PuzzleShelf extends ConsumerWidget {
  const PuzzleShelf({super.key, this.popFrom = 0});
  final int popFrom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    UnblockLevels.load(); // warm the level asset so Unblock opens instantly
    final stars = ref.watch(profileProvider.select((p) => p.puzzleStars));
    final p = ref.read(profileProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Puzzles', style: context.text.titleLarge),
        Text('Win every level. Neat play earns stars.', style: context.text.bodyMedium),
        const SizedBox(height: AppSpace.sm),
        for (var r = 0; r < puzzles.length; r += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (k, s) in puzzles.skip(r).take(2).indexed) ...[
                    if (k > 0) const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: PopIn.at(
                        popFrom + r + k,
                        _PuzzleTile(
                          spec: s,
                          level: nextLevelOf(p, s.id),
                          stars: (stars[s.id] ?? const <int>[]).fold(0, (a, b) => a + b),
                          onTap: () => context.push('/puzzle/${s.id}'),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PuzzleTile extends StatelessWidget {
  const _PuzzleTile({required this.spec, required this.level, required this.stars, required this.onTap});
  final PuzzleSpec spec;
  final int level, stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BoardTile(
    fill: spec.color,
    onTap: onTap,
    label: '${spec.title}. Level $level, $stars stars',
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(spec.emoji, style: const TextStyle(fontSize: 40, height: 1.1)),
        const SizedBox(height: 4),
        Text(spec.title, style: context.text.titleLarge!.copyWith(color: AppColors.on(spec.color))),
        const Spacer(),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: pieceDecoration(radius: 999, depth: 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Level $level',
                  style: context.text.labelSmall!.copyWith(color: AppColors.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const StarShape(filled: true, size: 13),
              const SizedBox(width: 2),
              Text('$stars', style: context.text.labelSmall!.copyWith(color: AppColors.ink)),
            ],
          ),
        ),
      ],
    ),
  );
}
