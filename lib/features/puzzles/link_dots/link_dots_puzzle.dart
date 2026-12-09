import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../puzzle_types.dart';

/// Placeholder for Link the Dots: "solve" it with one tap. Replaced by the real puzzle; keep the class name and constructor.
class LinkDotsPuzzle extends StatefulWidget {
  const LinkDotsPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<LinkDotsPuzzle> createState() => _LinkDotsPuzzleState();
}

class _LinkDotsPuzzleState extends State<LinkDotsPuzzle> {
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
        Text('Link the Dots, level ${widget.level.level}', style: context.text.titleLarge),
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
