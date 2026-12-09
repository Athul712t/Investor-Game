import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../puzzle_types.dart';

/// Placeholder for Tiny Nonogram: "solve" it with one tap. Replaced by the real puzzle; keep the class name and constructor.
class NonogramPuzzle extends StatefulWidget {
  const NonogramPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<NonogramPuzzle> createState() => _NonogramPuzzleState();
}

class _NonogramPuzzleState extends State<NonogramPuzzle> {
  @override
  void initState() {
    super.initState();
    widget.level.controller.onRestart = () {};
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Tiny Nonogram, level ${widget.level.level}', style: context.text.titleLarge),
        const SizedBox(height: AppSpace.md),
        ChunkyButton(
          label: 'Solve',
          expand: false,
          onPressed: () => widget.level.onSolved(const PuzzleOutcome(moves: 5, par: 5)),
        ),
      ],
    ),
  );
}
