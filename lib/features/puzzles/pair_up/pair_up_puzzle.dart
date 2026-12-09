import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'pair_up_data.dart';
import 'pair_up_logic.dart';

/// Pair Up: flip two cards, a term and its meaning. A move is one turn (two flips). No penalty for a miss.
class PairUpPuzzle extends StatefulWidget {
  const PairUpPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<PairUpPuzzle> createState() => _PairUpPuzzleState();
}

class _PairUpPuzzleState extends State<PairUpPuzzle> {
  List<PairData>? _pairs;
  PairUpBoard? _board;
  int _restarts = 0;
  Set<int> _hinted = {};
  Timer? _missTimer, _hintTimer, _doneTimer;
  bool _reported = false;

  PuzzleController get _ctl => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _ctl
      ..onRestart = _restart
      ..onHint = _hint
      ..onUndo = () {};
    _ctl.canUndo.value = false;
    loadPairs().then((p) {
      if (!mounted) return;
      _pairs = pickPairs(p, widget.level.level);
      setState(_newBoard);
    });
  }

  void _newBoard() {
    _board = PairUpBoard(buildDeck(_pairs!, widget.level.seed, _restarts));
    _ctl.moves.value = 0;
  }

  @override
  void didUpdateWidget(PairUpPuzzle old) {
    super.didUpdateWidget(old);
    if (!widget.level.active && old.level.active) {
      _missTimer?.cancel();
      _hintTimer?.cancel();
      setState(() {
        _board?.unflip();
        _hinted = {};
      });
    }
  }

  @override
  void dispose() {
    _missTimer?.cancel();
    _hintTimer?.cancel();
    _doneTimer?.cancel();
    super.dispose();
  }

  void _restart() {
    if (_pairs == null || _reported) return;
    _missTimer?.cancel();
    _hintTimer?.cancel();
    _doneTimer?.cancel();
    _restarts++;
    setState(() {
      _hinted = {};
      _newBoard();
    });
  }

  void _hint() {
    final b = _board;
    if (b == null || b.solved || !widget.level.active) return;
    _hintTimer?.cancel();
    setState(() => _hinted = b.nextHint().toSet());
    _hintTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _hinted = {});
    });
  }

  void _tap(int i) {
    final b = _board;
    if (b == null || !widget.level.active || _reported || _hinted.contains(i)) return;
    final r = b.flip(i);
    if (r == FlipResult.ignored) return;
    Sound.play(Sfx.tick);
    Haptics.light();
    _ctl.moves.value = b.moves;
    if (r == FlipResult.match) {
      Sound.play(Sfx.merge);
      if (b.solved) {
        _doneTimer = Timer(const Duration(milliseconds: 600), () {
          if (!mounted || _reported) return;
          _reported = true;
          Sound.play(Sfx.perfect);
          widget.level.onSolved(PuzzleOutcome(moves: b.moves, par: parFor(b.cards.length ~/ 2)));
        });
      }
    } else if (r == FlipResult.mismatch) {
      _missTimer = Timer(const Duration(milliseconds: 700), () {
        if (mounted) setState(b.unflip);
      });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    if (b == null) return const SizedBox.shrink();
    final (cols, rows) = gridFor(b.cards.length ~/ 2);
    const gap = 10.0;
    return LayoutBuilder(
      builder: (context, box) {
        final w = min(box.maxWidth, AppSpace.maxWidth) - 2 * AppSpace.md;
        final h = box.maxHeight - 2 * AppSpace.md;
        final cw = (w - gap * (cols - 1)) / cols, ch = min((h - gap * (rows - 1)) / rows, cw * 1.6);
        return Center(
          child: SizedBox(
            width: cols * cw + (cols - 1) * gap,
            height: rows * ch + (rows - 1) * gap,
            child: Stack(
              children: [
                for (var i = 0; i < b.cards.length; i++)
                  Positioned(
                    left: (i % cols) * (cw + gap),
                    top: (i ~/ cols) * (ch + gap),
                    width: cw,
                    height: ch,
                    child: _FlipCard(
                      key: ValueKey('card-$i'),
                      card: b.cards[i],
                      faceUp: b.matched.contains(i) || b.selected.contains(i) || _hinted.contains(i),
                      matched: b.matched.contains(i),
                      onTap: () => _tap(i),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FlipCard extends StatefulWidget {
  const _FlipCard({super.key, required this.card, required this.faceUp, required this.matched, required this.onTap});
  final PairCard card;
  final bool faceUp, matched;
  final VoidCallback onTap;

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with TickerProviderStateMixin {
  late final _flip = AnimationController(vsync: this, value: widget.faceUp ? 1 : 0);
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(_FlipCard old) {
    super.didUpdateWidget(old);
    final reduce = context.reduceMotion;
    if (widget.faceUp != old.faceUp) {
      final to = widget.faceUp ? 1.0 : 0.0;
      reduce ? _flip.value = to : _flip.animateWith(SpringSimulation(AppMotion.spring, _flip.value, to, 0));
    }
    if (widget.matched && !old.matched && !reduce) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _flip.dispose();
    _pop.dispose();
    super.dispose();
  }

  BoxDecoration _deco(Color fill) => pieceDecoration(fill: fill, radius: 14, depth: 3).copyWith(
    border: Border.all(color: widget.matched ? AppColors.green : AppColors.ink, width: widget.matched ? 4 : 2.5),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final fill = c.isTerm ? AppColors.yellow : AppColors.teal;
    final fg = AppColors.on(fill);
    final scaler = MediaQuery.textScalerOf(context);
    final front = DecoratedBox(
      decoration: _deco(fill),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: LayoutBuilder(
          builder: (context, box) {
            final style = c.isTerm
                ? context.text.titleLarge!.copyWith(color: fg)
                : context.text.titleSmall!.copyWith(color: fg, height: 1.15);
            final size = _fit(c.text, style, scaler, box.maxWidth, box.maxHeight, c.isTerm ? 22 : 15);
            return Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth),
                  child: Text(
                    c.text,
                    textAlign: TextAlign.center,
                    textScaler: scaler,
                    style: style.copyWith(fontSize: size),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final back = DecoratedBox(
      decoration: _deco(AppColors.blue),
      child: Center(
        child: Text('?', style: context.text.headlineSmall!.copyWith(color: AppColors.card)),
      ),
    );
    final label = widget.faceUp ? (c.isTerm ? 'Term: ${c.text}' : 'Meaning: ${c.text}') : 'Face down card';
    return Semantics(
      button: true,
      label: widget.matched ? '$label, matched' : label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => widget.onTap(),
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: Listenable.merge([_flip, _pop]),
            child: front,
            builder: (context, child) {
              final v = _flip.value.clamp(0.0, 1.0);
              final turn = Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(v * pi);
              return Transform.scale(
                scale: 1 + 0.1 * sin(_pop.value * pi),
                child: Transform(
                  alignment: Alignment.center,
                  transform: turn,
                  child: v > 0.5
                      ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: child)
                      : back,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Largest font size (down to 8) at which [text] wraps inside [w] x [h] without splitting a word, at the user's text scale.
double _fit(String text, TextStyle style, TextScaler scaler, double w, double h, double max) {
  final longest = text.split(' ').reduce((a, b) => a.length >= b.length ? a : b);
  double measure(String t, double s, double maxWidth, {bool height = false}) {
    final p = TextPainter(
      text: TextSpan(
        text: t,
        style: style.copyWith(fontSize: s),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth);
    final v = height ? p.height : p.width;
    p.dispose();
    return v;
  }

  for (var s = max; s > 8; s -= 1) {
    if (measure(longest, s, double.infinity) <= w && measure(text, s, w, height: true) <= h) return s;
  }
  return 8;
}
