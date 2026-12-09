import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'nonogram_logic.dart';

/// Tiny Nonogram. A move is one tap or one drag stroke; hints are free and not counted.
class NonogramPuzzle extends StatefulWidget {
  const NonogramPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<NonogramPuzzle> createState() => _NonogramPuzzleState();
}

/// Grid rectangle in the board canvas, for tests only.
@visibleForTesting
Rect debugGridRect = Rect.zero;

class _Layout {
  _Layout(this.cell, this.fs, this.clueW, this.clueH);
  final double cell, fs, clueW, clueH;
}

class _NonogramPuzzleState extends State<NonogramPuzzle> with SingleTickerProviderStateMixin {
  late NonogramData data;
  late List<int> grid;
  late List<double> pop; // time each cell started its pop, or -1
  late List<bool> rowDone, colDone;
  final history = <(List<int>, bool)>[]; // (grid before, counted as a move)
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _tps = <String, TextPainter>{};
  Duration _last = Duration.zero;
  double _t = 0, _hintUntil = -1, _revealAt = -1;
  int _hintCell = -1, _moves = 0, _pressed = -1, _paint = 0, _pointer = -1;
  List<int>? _before;
  Offset? _prev;
  bool _changed = false, _solved = false, _reduce = false;
  Timer? _doneTimer;
  _Layout? _lay;
  Size _scalerKey = Size.zero;

  PuzzleController get ctl => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _build();
    ctl.onUndo = _undo;
    ctl.onHint = _hint;
    ctl.onRestart = () => setState(_build);
  }

  void _build() {
    data = NonogramData.generate(widget.level.level, widget.level.seed);
    grid = List.filled(data.n * data.n, cellEmpty);
    pop = List.filled(data.n * data.n, -1);
    history.clear();
    _moves = 0;
    _solved = false;
    _pressed = _hintCell = -1;
    _hintUntil = _revealAt = -1;
    _doneTimer?.cancel();
    _sync();
    ctl.moves.value = 0;
    ctl.canUndo.value = false;
    _repaint.value++;
  }

  @override
  void didUpdateWidget(NonogramPuzzle old) {
    super.didUpdateWidget(old);
    if (!widget.level.active) _ticker.stop();
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _ticker.dispose();
    _repaint.dispose();
    ctl.onUndo = ctl.onHint = ctl.onRestart = null;
    super.dispose();
  }

  void _sync() {
    rowDone = [for (var i = 0; i < data.n; i++) data.rowOk(grid, i)];
    colDone = [for (var i = 0; i < data.n; i++) data.colOk(grid, i)];
  }

  bool get _animating =>
      _t < _hintUntil || (_revealAt >= 0 && _t < _revealAt + 1.3) || pop.any((p) => p >= 0 && _t - p < 0.5);

  void _wake() {
    if (!widget.level.active || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration d) {
    _t += (d - _last).inMicroseconds / 1e6;
    _last = d;
    _repaint.value++;
    if (!_animating) _ticker.stop();
  }

  // ---- input ----

  int _cellAt(Offset p) {
    final l = _lay!, n = data.n;
    final x = ((p.dx - l.clueW) / l.cell).floor(), y = ((p.dy - l.clueH) / l.cell).floor();
    return x < 0 || y < 0 || x >= n || y >= n ? -1 : y * n + x;
  }

  void _apply(int i) {
    if (i < 0 || grid[i] == _paint) return;
    grid[i] = _paint;
    _changed = true;
    if (_paint == cellFill) {
      if (!_reduce) pop[i] = _t;
      Sound.play(Sfx.tick, volume: 0.7);
      Haptics.select();
    } else {
      Haptics.light();
    }
  }

  void _down(PointerDownEvent e) {
    if (_pointer >= 0 || _solved || !widget.level.active || _lay == null) return;
    final i = _cellAt(e.localPosition);
    if (i < 0) return;
    _pointer = e.pointer;
    _before = List.of(grid);
    _changed = false;
    _paint = (grid[i] + 1) % 3; // empty -> fill -> X -> empty; a drag paints with this state
    _pressed = i;
    _prev = e.localPosition;
    _apply(i);
    _poke();
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final a = _prev!, b = e.localPosition;
    final steps = max(1, ((b - a).distance / (_lay!.cell / 3)).ceil());
    for (var s = 1; s <= steps; s++) {
      _apply(_cellAt(Offset.lerp(a, b, s / steps)!));
    }
    _prev = b;
    _pressed = _cellAt(b);
    _poke();
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = -1;
    _pressed = -1;
    if (_changed) {
      history.add((_before!, true));
      _moves++;
      _after();
    }
    _poke();
  }

  void _poke() {
    _repaint.value++;
    _wake();
  }

  void _after() {
    _sync();
    ctl.moves.value = _moves;
    ctl.canUndo.value = history.isNotEmpty;
    if (!data.solved(grid)) return;
    _solved = true;
    ctl.canUndo.value = false;
    _revealAt = _t;
    if (_reduce) _revealAt = _t - 10;
    Sound.play(Sfx.perfect);
    _doneTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted) widget.level.onSolved(PuzzleOutcome(moves: _moves, par: data.par));
    });
    setState(() {});
  }

  void _undo() {
    if (_solved || history.isEmpty) return;
    final (before, counted) = history.removeLast();
    grid = before;
    if (counted) _moves--;
    _hintCell = -1;
    _hintUntil = -1;
    _after();
    _poke();
  }

  void _hint() {
    if (_solved || !widget.level.active) return;
    final h = data.hint(grid);
    if (h == null) return;
    history.add((List.of(grid), false));
    grid[h.$1] = h.$2;
    if (h.$2 == cellFill && !_reduce) pop[h.$1] = _t;
    _hintCell = h.$1;
    _hintUntil = _t + 1.4;
    Sound.play(Sfx.tick);
    Haptics.light();
    _after();
    _poke();
  }

  // ---- layout ----

  TextPainter _tp(String s, double fs, Color color, TextScaler scaler) {
    final key = '$s|$fs|${color.toARGB32()}|${scaler.scale(1)}';
    return _tps[key] ??= TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w800, fontSize: fs, color: color, height: 1),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
  }

  _Layout _layout(Size area, TextScaler scaler) {
    final n = data.n;
    var best = _Layout(20, 10, 40, 40);
    for (var c = 60.0; c >= 20; c -= 1) {
      final fs = (c * 0.5).clamp(10.0, 20.0);
      double rowW = 0, colH = 0;
      for (final cl in data.rowClues) {
        var w = 0.0;
        for (final v in cl) {
          w += _tp('$v', fs, AppColors.ink, scaler).width + fs * 0.4;
        }
        rowW = max(rowW, w + fs * 0.3);
      }
      final lh = _tp('0', fs, AppColors.ink, scaler).height;
      for (final cl in data.colClues) {
        colH = max(colH, cl.length * (lh + fs * 0.1) + fs * 0.3);
      }
      best = _Layout(c, fs, rowW, colH);
      if (rowW + c * n + AppSpace.depth <= area.width && colH + c * n + AppSpace.depth <= area.height) break;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    _reduce = context.reduceMotion;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final area = Size(box.maxWidth - 16, box.maxHeight - 16);
        if (_scalerKey != area || _lay == null) {
          _scalerKey = area;
          _lay = _layout(area, scaler);
        }
        final l = _lay!, n = data.n;
        debugGridRect = Rect.fromLTWH(l.clueW, l.clueH, l.cell * n, l.cell * n);
        final size = Size(l.clueW + l.cell * n + AppSpace.depth, l.clueH + l.cell * n + AppSpace.depth);
        final filled = grid.where((g) => g == cellFill).length;
        return Center(
          child: Semantics(
            label: 'Nonogram, $n by $n grid, $filled cells filled. Tap to fill, again for a cross, again to clear.',
            child: Listener(
              onPointerDown: _down,
              onPointerMove: _move,
              onPointerUp: _up,
              onPointerCancel: _up,
              child: CustomPaint(size: size, painter: _BoardPainter(this, l, scaler, _repaint)),
            ),
          ),
        );
      },
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s, this.l, this.scaler, Listenable repaint) : super(repaint: repaint);
  final _NonogramPuzzleState s;
  final _Layout l;
  final TextScaler scaler;

  static final _fill = Paint(), _line = Paint()..style = PaintingStyle.stroke;
  static final _muted = Color.lerp(AppColors.track, AppColors.ink, 0.3)!;

  @override
  void paint(Canvas canvas, Size size) {
    final n = s.data.n, c = l.cell, t = s._t;
    final gx = l.clueW, gy = l.clueH, gw = c * n;
    final board = Rect.fromLTWH(gx, gy, gw, gw);

    // Clues sit on the paper; muted once their line is satisfied.
    for (var i = 0; i < n; i++) {
      final rc = s.data.rowClues[i], cc = s.data.colClues[i];
      final rcol = s.rowDone[i] ? _muted : AppColors.ink, ccol = s.colDone[i] ? _muted : AppColors.ink;
      var x = gx - l.fs * 0.3;
      for (var k = rc.length - 1; k >= 0; k--) {
        final tp = s._tp('${rc[k]}', l.fs, rcol, scaler);
        x -= tp.width + l.fs * 0.4;
        tp.paint(canvas, Offset(x + l.fs * 0.2, gy + i * c + (c - tp.height) / 2));
      }
      var y = gy - l.fs * 0.3;
      for (var k = cc.length - 1; k >= 0; k--) {
        final tp = s._tp('${cc[k]}', l.fs, ccol, scaler);
        y -= tp.height + l.fs * 0.1;
        tp.paint(canvas, Offset(gx + i * c + (c - tp.width) / 2, y));
      }
    }

    // Board piece: ink outline, hard shadow.
    final rr = RRect.fromRectAndRadius(board, const Radius.circular(8));
    _fill.color = AppColors.ink;
    canvas.drawRRect(rr.shift(const Offset(0, AppSpace.depth - 1)), _fill);
    _fill.color = AppColors.card;
    canvas.drawRRect(rr, _fill);
    canvas.save();
    canvas.clipRRect(rr);
    _line.color = AppColors.track;
    _line.strokeWidth = 1;
    for (var i = 1; i < n; i++) {
      final thick = n == 10 && i == 5;
      _line.color = thick ? AppColors.ink : AppColors.track;
      _line.strokeWidth = thick ? 2 : 1;
      canvas.drawLine(Offset(gx + i * c, gy), Offset(gx + i * c, gy + gw), _line);
      canvas.drawLine(Offset(gx, gy + i * c), Offset(gx + gw, gy + i * c), _line);
    }

    final reveal = s._revealAt >= 0 ? t - s._revealAt : -1.0;
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, col = i % n;
      final rect = Rect.fromLTWH(gx + col * c, gy + r * c, c, c);
      final st = s.grid[i];
      if (i == s._pressed) {
        _fill.color = AppColors.paperDeep;
        canvas.drawRect(rect.deflate(1), _fill);
      }
      if (st == cellFill) {
        final age = s.pop[i] < 0 ? 9.0 : t - s.pop[i];
        var scale = age > 0.5 ? 1.0 : 1 - 0.35 * exp(-9 * age) * cos(18 * age);
        var color = AppColors.blue;
        if (reveal >= 0) {
          final delay = (r + col) / (2 * n - 2) * 0.5;
          final p = ((reveal - delay) / 0.3).clamp(0.0, 1.0);
          color = Color.lerp(AppColors.blue, AppColors.yellow, p)!;
          scale *= 1 + 0.12 * sin(pi * p);
        }
        if (i == s._pressed) scale *= 0.9;
        final cell = RRect.fromRectAndRadius(
          Rect.fromCenter(center: rect.center, width: (c - 4) * scale, height: (c - 4) * scale),
          Radius.circular(c * 0.2),
        );
        _fill.color = color;
        canvas.drawRRect(cell, _fill);
        _line.color = AppColors.ink;
        _line.strokeWidth = 2;
        canvas.drawRRect(cell, _line);
      } else if (st == cellMark) {
        _line
          ..color = AppColors.inkDim
          ..strokeWidth = max(2.0, c * 0.08)
          ..strokeCap = StrokeCap.round;
        final m = c * 0.3;
        canvas.drawLine(rect.topLeft + Offset(m, m), rect.bottomRight - Offset(m, m), _line);
        canvas.drawLine(rect.topRight + Offset(-m, m), rect.bottomLeft + Offset(m, -m), _line);
        _line.strokeCap = StrokeCap.butt;
      }
    }

    if (s._hintCell >= 0 && t < s._hintUntil) {
      final center = Offset(gx + (s._hintCell % n + 0.5) * c, gy + (s._hintCell ~/ n + 0.5) * c);
      _line
        ..color = AppColors.green
        ..strokeWidth = 3.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: c * (0.95 + 0.06 * sin(t * 12)),
            height: c * (0.95 + 0.06 * sin(t * 12)),
          ),
          Radius.circular(c * 0.25),
        ),
        _line,
      );
    }
    canvas.restore();
    _line.color = AppColors.ink;
    _line.strokeWidth = AppSpace.outline;
    canvas.drawRRect(rr, _line);

    // A small sparkle after the reveal sweeps across.
    if (reveal > 0.35) {
      final k = ((reveal - 0.35) / 0.6).clamp(0.0, 1.0);
      final a = sin(pi * k) * c * 0.55;
      _fill.color = AppColors.card;
      _line.color = AppColors.ink;
      _line.strokeWidth = 1.5;
      for (final p in [Offset(gx + gw * 0.82, gy + gw * 0.14), Offset(gx + gw * 0.2, gy + gw * 0.78)]) {
        final path = Path()
          ..moveTo(p.dx, p.dy - a)
          ..quadraticBezierTo(p.dx, p.dy, p.dx + a, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + a)
          ..quadraticBezierTo(p.dx, p.dy, p.dx - a, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - a);
        canvas.drawPath(path, _fill);
        canvas.drawPath(path, _line);
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
