import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/profile.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'puzzle_registry.dart';
import 'puzzle_types.dart';

/// Stars held for [level] (1-based) of [puzzleId], 0 when not cleared yet.
int starsOf(Profile p, String puzzleId, int level) {
  final list = p.puzzleStars[puzzleId] ?? const <int>[];
  return level <= list.length ? list[level - 1] : 0;
}

/// The level to play next: the first one without stars.
int nextLevelOf(Profile p, String puzzleId) {
  final list = p.puzzleStars[puzzleId] ?? const <int>[];
  final i = list.indexOf(0);
  return (i < 0 ? list.length : i) + 1;
}

int totalStarsOf(Profile p, String puzzleId) => (p.puzzleStars[puzzleId] ?? const <int>[]).fold(0, (a, b) => a + b);

/// How a level ended. [skipped] (reel only) means no stars, no rewards and the level stays unsolved.
class PuzzleResult {
  const PuzzleResult({
    required this.puzzleId,
    required this.level,
    this.outcome,
    this.coins = 0,
    this.xp = 0,
    this.skipped = false,
  });
  final String puzzleId;
  final int level;
  final PuzzleOutcome? outcome;
  final int coins, xp;
  final bool skipped;
  int get stars => outcome?.stars ?? 0;
}

/// One puzzle level: header, board, Undo / Hint / Restart, and the win overlay.
/// No Scaffold or navigation, so the standalone screen and the reel card share it.
class PuzzleRun extends ConsumerStatefulWidget {
  const PuzzleRun({
    super.key,
    required this.puzzleId,
    required this.level,
    this.reel = false,
    this.active = true,
    this.onFinished,
    this.onNext,
    this.onLevels,
    this.onLeave,
  });
  final String puzzleId;
  final int level;
  final bool reel;

  /// False while off screen: the puzzle is not built until the first time this is true.
  final bool active;
  final ValueChanged<PuzzleResult>? onFinished;
  final VoidCallback? onNext, onLevels, onLeave;

  /// The reel offers Skip after this long, since a level has no fail state to end the card.
  static const skipAfter = Duration(seconds: 120);

  @override
  ConsumerState<PuzzleRun> createState() => _PuzzleRunState();
}

class _PuzzleRunState extends ConsumerState<PuzzleRun> {
  final _controller = PuzzleController();
  final _clock = Stopwatch();
  bool _started = false, _canSkip = false;
  Timer? _skipTimer;
  PuzzleResult? _result;

  @override
  void initState() {
    super.initState();
    if (widget.active) _start();
  }

  @override
  void didUpdateWidget(PuzzleRun old) {
    super.didUpdateWidget(old);
    if (widget.active && !_started) _start();
  }

  void _start() {
    _started = true;
    _clock.start();
    if (widget.reel) {
      _skipTimer = Timer(PuzzleRun.skipAfter, () {
        if (mounted && _result == null) setState(() => _canSkip = true);
      });
    }
  }

  @override
  void dispose() {
    _skipTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _solved(PuzzleOutcome o) {
    if (_result != null || !mounted) return;
    _skipTimer?.cancel();
    final paid = ref
        .read(profileProvider.notifier)
        .recordPuzzle(widget.puzzleId, widget.level, o.stars, durationMs: _clock.elapsedMilliseconds);
    _finish(PuzzleResult(puzzleId: widget.puzzleId, level: widget.level, outcome: o, coins: paid.coins, xp: paid.xp));
  }

  void _skip() {
    if (_result != null) return;
    _finish(PuzzleResult(puzzleId: widget.puzzleId, level: widget.level, skipped: true));
  }

  void _finish(PuzzleResult r) {
    setState(() => _result = r);
    widget.onFinished?.call(r);
  }

  @override
  Widget build(BuildContext context) {
    final spec = puzzleById(widget.puzzleId);
    if (spec == null || !_started) return const SizedBox.expand();
    final r = _result;
    return Column(
      children: [
        _Header(
          spec: spec,
          level: widget.level,
          controller: _controller,
          onLeave: widget.reel ? null : widget.onLeave,
          onLevels: widget.reel ? null : widget.onLevels,
          onSkip: widget.reel && _canSkip && r == null ? _skip : null,
        ),
        Expanded(
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
                      child: Container(
                        decoration: pieceDecoration(fill: AppColors.tint(spec.color, 0.86), radius: 16, depth: 4),
                        padding: const EdgeInsets.all(6),
                        margin: const EdgeInsets.only(bottom: 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: spec.build(
                            PuzzleLevel(
                              puzzleId: spec.id,
                              level: widget.level,
                              controller: _controller,
                              onSolved: _solved,
                              active: widget.active && r == null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _ToolBar(controller: _controller, enabled: r == null),
                ],
              ),
              if (r != null && !r.skipped)
                Positioned.fill(
                  child: _WinOverlay(
                    result: r,
                    reel: widget.reel,
                    color: spec.color,
                    onNext: widget.onNext,
                    onLevels: widget.onLevels,
                  ),
                ),
              if (r != null && r.skipped) const Positioned.fill(child: _Skipped()),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.spec,
    required this.level,
    required this.controller,
    this.onLeave,
    this.onLevels,
    this.onSkip,
  });
  final PuzzleSpec spec;
  final int level;
  final PuzzleController controller;
  final VoidCallback? onLeave, onLevels, onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final held = ref.watch(profileProvider.select((p) => starsOf(p, spec.id, level)));
    return Padding(
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Row(
        children: [
          if (onLeave != null) ...[
            _SquareButton(label: 'Back', onTap: onLeave!, child: const Icon(Icons.arrow_back_rounded)),
            const SizedBox(width: AppSpace.sm),
          ],
          Text(spec.emoji, style: const TextStyle(fontSize: 30, height: 1.1)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(spec.title, style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                Row(
                  children: [
                    Flexible(child: Text('Level $level', style: context.text.titleSmall, maxLines: 1)),
                    if (held > 0) ...[const SizedBox(width: 6), StarRow(stars: held, size: 14)],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          ValueListenableBuilder(
            valueListenable: controller.moves,
            builder: (_, m, _) => Semantics(
              label: 'Moves $m',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: pieceDecoration(radius: 12, depth: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('MOVES', style: context.text.labelSmall),
                    Text('$m', style: context.text.titleLarge),
                  ],
                ),
              ),
            ),
          ),
          if (onLevels != null) ...[
            const SizedBox(width: AppSpace.sm),
            _SquareButton(label: 'Levels', onTap: onLevels!, child: const Icon(Icons.grid_view_rounded)),
          ],
          if (onSkip != null) ...[
            const SizedBox(width: AppSpace.sm),
            Pressable(
              label: 'Skip this puzzle',
              onTap: onSkip,
              builder: (_, down) => Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: pieceDecoration(fill: AppColors.paperDeep, radius: 14, depth: down ? 0 : 3),
                child: Text('Skip', style: context.text.titleSmall),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    onTap: onTap,
    builder: (_, down) => Container(
      width: 48,
      height: 48,
      margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 0 : 3),
      decoration: pieceDecoration(radius: 14, depth: down ? 0 : 3),
      child: IconTheme(
        data: const IconThemeData(color: AppColors.ink),
        child: child,
      ),
    ),
  );
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({required this.controller, required this.enabled});
  final PuzzleController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
    child: Row(
      children: [
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: controller.canUndo,
            builder: (_, can, _) => _ToolButton(
              label: 'Undo',
              icon: const Icon(Icons.undo_rounded, size: 22),
              onTap: enabled && can ? controller.undo : null,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: _ToolButton(
            label: 'Hint',
            color: AppColors.yellow,
            icon: const _Bulb(),
            onTap: enabled ? controller.hint : null,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: _ToolButton(
            label: 'Restart',
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onTap: enabled ? controller.restart : null,
          ),
        ),
      ],
    ),
  );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.label, required this.icon, required this.onTap, this.color = AppColors.card});
  final String label;
  final Widget icon;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null ? AppColors.inkDim : AppColors.ink;
    return Pressable(
      label: label,
      onTap: onTap,
      builder: (_, down) => Container(
        height: 52,
        margin: EdgeInsets.only(top: down ? 4 : 0, bottom: down ? 0 : 4),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: pieceDecoration(fill: onTap == null ? AppColors.track : color, radius: 14, depth: down ? 0 : 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: IconTheme(
            data: IconThemeData(color: fg),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: 6),
                Text(label, style: context.text.titleLarge!.copyWith(color: fg, fontSize: 18)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hint pictogram: a light bulb with a screw base.
class _Bulb extends StatelessWidget {
  const _Bulb();

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size(18, 24), painter: _BulbPainter());
}

class _BulbPainter extends CustomPainter {
  const _BulbPainter();
  static final _fill = Paint()..color = AppColors.card;
  static final _ink = Paint()..color = AppColors.ink;
  static final _line = Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glass = Offset(w / 2, h * 0.36);
    final r = w * 0.44;
    canvas.drawCircle(glass, r, _fill);
    canvas.drawCircle(glass, r, _line);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.28, h * 0.66, w * 0.44, h * 0.26), const Radius.circular(2)),
      _ink,
    );
    canvas.drawLine(Offset(w * 0.42, h * 0.48), Offset(w * 0.42, h * 0.3), _line);
    canvas.drawLine(Offset(w * 0.58, h * 0.48), Offset(w * 0.58, h * 0.3), _line);
  }

  @override
  bool shouldRepaint(_) => false;
}

/// A row of [max] painted stars, the first [stars] filled.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 16, this.max = 3});
  final int stars, max;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$stars of $max stars',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (var i = 0; i < max; i++) StarShape(filled: i < stars, size: size)],
    ),
  );
}

class StarShape extends StatelessWidget {
  const StarShape({super.key, required this.filled, this.size = 16});
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: filled ? _StarPainter.on : _StarPainter.off);
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.fill);
  final Paint fill;
  static final on = _StarPainter(Paint()..color = AppColors.yellow);
  static final off = _StarPainter(Paint()..color = AppColors.track);
  static final _line = Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;

  /// Unit star (radius 1 around the origin), built once.
  static final _unit = () {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final r = i.isEven ? 1.0 : 0.48;
      i == 0 ? p.moveTo(r * cos(a), r * sin(a)) : p.lineTo(r * cos(a), r * sin(a));
    }
    return p..close();
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 2;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 + s * 0.06);
    canvas.scale(s * 0.92);
    canvas.drawPath(_unit, fill);
    _line.strokeWidth = (s < 12 ? 1.6 : 2.5) / (s * 0.92);
    canvas.drawPath(_unit, _line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.fill != fill;
}

/// "Level N cleared!": the card springs in, then each star pops with a coin sound, then the rewards roll up.
class _WinOverlay extends StatefulWidget {
  const _WinOverlay({required this.result, required this.reel, required this.color, this.onNext, this.onLevels});
  final PuzzleResult result;
  final bool reel;
  final Color color;
  final VoidCallback? onNext, onLevels;

  @override
  State<_WinOverlay> createState() => _WinOverlayState();
}

class _WinOverlayState extends State<_WinOverlay> with SingleTickerProviderStateMixin {
  static const _cardEnd = 0.22, _starGap = 0.2;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  int _popped = 0;

  double _starAt(int i) => _cardEnd + 0.06 + i * _starGap;

  @override
  void initState() {
    super.initState();
    _c.addListener(_tick);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _tick();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.reduceMotion ? _c.value = 1 : _c.forward();
    });
  }

  void _tick() {
    final stars = widget.result.stars;
    while (_popped < stars && _c.value >= _starAt(_popped)) {
      _popped++;
      Sound.play(Sfx.coin);
      Haptics.light();
    }
    if (_popped == stars && _c.value >= 1) {
      _popped++;
      Sound.play(Sfx.levelUp);
      Haptics.medium();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result, o = r.outcome!;
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: min(box.maxWidth - 2 * AppSpace.md, 360),
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, child) => Transform.scale(
                  scale: 0.6 + 0.4 * Curves.easeOutBack.transform((_c.value / _cardEnd).clamp(0, 1)),
                  child: child,
                ),
                child: Container(
                  decoration: pieceDecoration(),
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Level ${r.level} cleared!', style: context.text.headlineSmall, textAlign: TextAlign.center),
                      const SizedBox(height: AppSpace.md),
                      Semantics(
                        label: '${r.stars} of 3 stars',
                        excludeSemantics: true,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [for (var i = 0; i < 3; i++) _popStar(i, i < r.stars)],
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        '${o.moves} moves  ·  par ${o.par}',
                        style: context.text.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpace.md),
                      _Rewards(coins: r.coins, xp: r.xp),
                      const SizedBox(height: AppSpace.md),
                      if (widget.reel)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.keyboard_arrow_up_rounded, color: AppColors.inkDim),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Swipe up for the next card',
                                style: context.text.bodyMedium!.copyWith(color: AppColors.inkDim),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        ChunkyButton(label: 'Next level', onPressed: widget.onNext),
                        const SizedBox(height: AppSpace.sm),
                        ChunkyButton(label: 'Levels', color: AppColors.card, onPressed: widget.onLevels),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _popStar(int i, bool filled) {
    const size = 64.0;
    final star = Padding(
      padding: EdgeInsets.only(bottom: i == 1 ? 12 : 0),
      child: StarShape(filled: filled, size: size),
    );
    if (!filled) return star;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = ((_c.value - _starAt(i)) / 0.16).clamp(0.0, 1.0);
        return Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: i == 1 ? 12 : 0),
              child: const StarShape(filled: false, size: size),
            ),
            Transform.scale(scale: Curves.elasticOut.transform(t), child: child),
          ],
        );
      },
      child: star,
    );
  }
}

class _Rewards extends StatelessWidget {
  const _Rewards({required this.coins, required this.xp});
  final int coins, xp;

  @override
  Widget build(BuildContext context) {
    final style = context.text.titleLarge;
    final roll = context.reduceMotion ? Duration.zero : const Duration(milliseconds: 900);
    Widget count(int v, String suffix) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v.toDouble()),
      duration: roll,
      curve: Curves.easeOutCubic,
      builder: (_, n, _) => Text('+${n.round()}$suffix', style: style),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpace.md,
      runSpacing: AppSpace.sm,
      children: [
        if (coins > 0)
          Semantics(
            label: '$coins coins',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [const Coin3D(size: 24, spin: false), const SizedBox(width: 6), count(coins, '')],
            ),
          ),
        Semantics(
          label: '$xp XP',
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: const Icon(Icons.bolt_rounded, size: 15, color: AppColors.card),
              ),
              const SizedBox(width: 6),
              count(xp, ' XP'),
            ],
          ),
        ),
        if (coins == 0) Text('Replay: best stars kept', style: context.text.bodyMedium),
      ],
    );
  }
}

class _Skipped extends StatelessWidget {
  const _Skipped();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Container(
        decoration: pieceDecoration(),
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Skipped', style: context.text.headlineSmall),
            const SizedBox(height: AppSpace.xs),
            Text('This level waits for you next time.', style: context.text.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.md),
            Text(
              'Swipe up for the next card',
              style: context.text.bodyMedium!.copyWith(color: AppColors.inkDim),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}
