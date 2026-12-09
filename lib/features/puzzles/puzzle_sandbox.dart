import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'puzzle_registry.dart';
import 'puzzle_types.dart';

/// Dev route `/puzzle-sandbox/<id>/<level>`: a bare puzzle with Undo, Hint, Restart and a result line.
/// The real screen with rewards and level progress is built on top of the same contract.
class PuzzleSandbox extends StatefulWidget {
  const PuzzleSandbox({super.key, required this.puzzleId, required this.level});
  final String puzzleId;
  final int level;

  @override
  State<PuzzleSandbox> createState() => _PuzzleSandboxState();
}

class _PuzzleSandboxState extends State<PuzzleSandbox> {
  final _controller = PuzzleController();
  PuzzleOutcome? _outcome;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = puzzleById(widget.puzzleId);
    if (spec == null) return const Scaffold(body: Center(child: Text('Unknown puzzle')));
    return AppScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(
              children: [
                Expanded(child: Text('${spec.title}  ·  Level ${widget.level}', style: context.text.titleLarge)),
                ValueListenableBuilder(
                  valueListenable: _controller.moves,
                  builder: (_, m, _) => Text('Moves $m', style: context.text.titleMedium),
                ),
              ],
            ),
          ),
          Expanded(
            child: spec.build(
              PuzzleLevel(
                puzzleId: spec.id,
                level: widget.level,
                controller: _controller,
                onSolved: (o) => setState(() => _outcome = o),
              ),
            ),
          ),
          if (_outcome != null)
            Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Panel(
                accent: AppColors.green,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Solved: ${_outcome!.moves} moves, par ${_outcome!.par}, ${_outcome!.stars} stars',
                        style: context.text.titleSmall,
                      ),
                    ),
                    ChunkyButton(
                      label: 'Next',
                      expand: false,
                      onPressed: () => context.pushReplacement('/puzzle-sandbox/${spec.id}/${widget.level + 1}'),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
            child: Row(
              children: [
                Expanded(
                  child: ChunkyButton(label: 'Undo', color: AppColors.card, onPressed: _controller.undo),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: ChunkyButton(label: 'Hint', color: AppColors.yellow, onPressed: _controller.hint),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: ChunkyButton(label: 'Restart', color: AppColors.card, onPressed: _controller.restart),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
