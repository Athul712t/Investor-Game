import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'coin_sort_logic.dart';

/// Coin colours: the app palette plus pink, brown and grey. Every colour also has its own mark on the coin.
const _coinColours = <Color>[
  AppColors.red,
  AppColors.blue,
  AppColors.yellow,
  AppColors.green,
  AppColors.orange,
  AppColors.teal,
  Color(0xFFFF8FBF),
  Color(0xFF8A5A33),
  Color(0xFFA9AFB8),
];
const _coinNames = ['red', 'blue', 'yellow', 'green', 'orange', 'teal', 'pink', 'brown', 'grey'];
const _markNames = ['circle', 'square', 'triangle', 'star', 'diamond', 'plus', 'bar', 'hexagon', 'drop'];

const _staggerMs = 90.0; // gap between coins dropping into the destination
const _flightMs = 300.0;
const _winDelayMs = 450.0;

/// One pour in flight. Coin `m` (0 = topmost) leaves at `start + m * 90 ms`.
class _Flight {
  _Flight(this.from, this.to, this.k, this.destBase, this.colour, this.start);
  final int from, to, k, destBase, colour;
  final double start;
  double get endMs => start + (k - 1) * _staggerMs + _flightMs;
}

/// Coin Sort. A move is one successful pour (tapping a jar then a legal destination jar).
class CoinSortPuzzle extends StatefulWidget {
  const CoinSortPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<CoinSortPuzzle> createState() => _CoinSortPuzzleState();
}

class _CoinSortPuzzleState extends State<CoinSortPuzzle> with SingleTickerProviderStateMixin {
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  double _ms = 0;

  late Jars _start, _jars;
  final _history = <Jars>[];
  late int _par;
  int _moves = 0;
  bool _reduce = false;

  int? _sel;
  int _liftJar = -1;
  double _lift = 0;
  _Flight? _flight;
  int _shakeJar = -1;
  double _shakeAt = -1e9;
  Pour? _hint;
  late List<double?> _doneAt;
  double? _winAt;
  bool _fired = false;

  PuzzleController get _c => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _bind();
    _load();
  }

  void _bind() {
    _c.onUndo = _undo;
    _c.onHint = _showHint;
    _c.onRestart = () => _reset(_start);
  }

  void _load() {
    _start = generateLevel(widget.level.level, widget.level.seed);
    _par = parFor(_start);
    _reset(_start, notify: false);
  }

  void _reset(Jars from, {bool notify = true}) {
    _jars = cloneJars(from);
    _history.clear();
    _moves = 0;
    _clearTransient();
    _winAt = null;
    _fired = false;
    _syncDone(animate: false);
    if (notify) {
      _publish();
      setStateSafe();
    }
  }

  void _clearTransient() {
    _sel = null;
    _liftJar = -1;
    _lift = 0;
    _flight = null;
    _hint = null;
    _shakeAt = -1e9;
  }

  void setStateSafe() {
    if (mounted) setState(() {});
    _repaint.value++;
  }

  void _publish() {
    _c.moves.value = _moves;
    _c.canUndo.value = _history.isNotEmpty;
  }

  void _syncDone({required bool animate}) {
    final old = animate ? _doneAt : null;
    var fresh = false;
    _doneAt = [
      for (var j = 0; j < _jars.length; j++)
        if (!isComplete(_jars[j])) null else if (old != null && old[j] != null) old[j] else if (animate) _ms else -1e9,
    ];
    if (animate) fresh = [for (var j = 0; j < _jars.length; j++) _doneAt[j] != null && old?[j] == null].contains(true);
    if (fresh) {
      Sound.play(Sfx.perfect);
      Haptics.select();
    }
  }

  @override
  void didUpdateWidget(CoinSortPuzzle old) {
    super.didUpdateWidget(old);
    if (old.level.controller != _c) _bind();
    if (old.level.level != widget.level.level || old.level.puzzleId != widget.level.puzzleId) {
      _load();
      WidgetsBinding.instance.addPostFrameCallback((_) => _publish());
    }
    _ticker.muted = !widget.level.active;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _wake() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _ms += dt * 1000;
    final target = _sel == null ? 0.0 : 1.0;
    _lift += (target - _lift) * (1 - exp(-dt * 24));
    if ((target - _lift).abs() < 0.01) _lift = target;

    final f = _flight;
    if (f != null && _ms >= f.endMs) {
      _flight = null;
      _afterPour();
    }
    if (_winAt != null && !_fired && _ms - _winAt! >= _winDelayMs) {
      _fired = true;
      widget.level.onSolved(PuzzleOutcome(moves: _moves, par: _par));
    }
    final busy =
        _flight != null ||
        _lift != target ||
        _ms - _shakeAt < 320 ||
        (_winAt != null && !_fired) ||
        _doneAt.any((t) => t != null && _ms - t < 260);
    _repaint.value++;
    if (!busy) _ticker.stop();
  }

  void _afterPour() {
    _syncDone(animate: true);
    if (isSolved(_jars) && _winAt == null) _winAt = _ms;
    _wake();
    setStateSafe();
  }

  void _tap(int j) {
    if (!widget.level.active || _flight != null || _winAt != null) return;
    _hint = null;
    final s = _sel;
    if (s == null) {
      if (_jars[j].isEmpty || isComplete(_jars[j])) return _shake(j);
      _sel = j;
      _liftJar = j;
      if (_reduce) _lift = 1;
      Sound.play(Sfx.tick);
      Haptics.select();
    } else if (s == j) {
      _sel = null;
    } else if (canPour(_jars, s, j)) {
      return _doPour(s, j);
    } else {
      _sel = null;
      _shake(j);
    }
    _wake();
    setStateSafe();
  }

  void _shake(int j) {
    _sel = null;
    _shakeJar = j;
    _shakeAt = _ms;
    Haptics.light();
    _wake();
    setStateSafe();
  }

  void _doPour(int a, int b) {
    _history.add(cloneJars(_jars));
    final base = _jars[b].length, colour = _jars[a].last;
    final k = pour(_jars, a, b);
    _moves++;
    _sel = null;
    Sound.play(Sfx.merge);
    Haptics.light();
    _publish();
    if (_reduce) {
      _lift = 0;
      _afterPour();
    } else {
      _flight = _Flight(a, b, k, base, colour, _ms);
      _lift = 1;
      _wake();
      setStateSafe();
    }
  }

  void _undo() {
    if (_history.isEmpty || _winAt != null) return;
    _jars = _history.removeLast();
    _moves--;
    _clearTransient();
    _syncDone(animate: false);
    _publish();
    setStateSafe();
  }

  void _showHint() {
    if (_flight != null || _winAt != null) return;
    _sel = null;
    _hint = hintMove(_jars);
    _wake();
    setStateSafe();
  }

  String _label(int j) {
    final jar = _jars[j];
    final what = jar.isEmpty ? 'empty' : jar.map((c) => '${_coinNames[c]} ${_markNames[c]}').join(', ');
    return 'Jar ${j + 1}, ${isComplete(jar) ? 'complete, ' : ''}$what${_sel == j ? ', selected' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    _reduce = context.reduceMotion;
    _ticker.muted = !widget.level.active;
    return LayoutBuilder(
      builder: (context, box) {
        final geo = _Geo(box.biggest, _jars.length);
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _BoardPainter(this, geo, _repaint))),
            ),
            for (var j = 0; j < _jars.length; j++)
              Positioned.fromRect(
                rect: geo.hit[j],
                child: Semantics(
                  button: true,
                  label: _label(j),
                  onTap: () => _tap(j),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (_) => _tap(j),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Board geometry for a given size and jar count (one row up to 6 jars, else two).
class _Geo {
  _Geo(Size size, int jars) {
    // Pick the row count (1 to 3) that allows the biggest coins; fewer rows win ties.
    var rows = 1, perRow = jars;
    var best = 0.0;
    for (var r = 1; r <= 3; r++) {
      final n = (jars / r).ceil();
      final fit = min(64.0, min((size.width - 24) / (n * 1.3 + (n - 1) * 0.28), (size.height - 8) / (r * 4.5)));
      if (fit > best * 1.25) (rows, perRow, best) = (r, n, fit);
    }
    d = best;
    pitch = d * 0.62;
    jw = d * 1.3;
    jh = pitch * jarCapacity + d * 0.5;
    final gap = d * 0.28, rowH = jh + d * 1.5;
    final oy = (size.height - rows * rowH) / 2;
    for (var i = 0; i < jars; i++) {
      final r = i ~/ perRow, inRow = r == rows - 1 ? jars - r * perRow : perRow;
      final x0 = (size.width - (inRow * jw + (inRow - 1) * gap)) / 2 + (i - r * perRow) * (jw + gap);
      final top = oy + r * rowH + d * 1.5;
      rects.add(Rect.fromLTWH(x0, top, jw, jh));
      hit.add(Rect.fromLTRB(x0 - gap / 2, top - d * 1.5, x0 + jw + gap / 2, top + jh + d * 0.2));
    }
  }
  late final double d, pitch, jw, jh;
  final rects = <Rect>[], hit = <Rect>[];
}

final _marks = List<Path?>.filled(9, null);

Path _markPath(int i) => _marks[i] ??= switch (i) {
  0 => (Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.95))),
  1 => (Path()..addRect(const Rect.fromLTRB(-0.8, -0.8, 0.8, 0.8))),
  2 => _poly([const Offset(0, -1), const Offset(1, 0.8), const Offset(-1, 0.8)]),
  3 => _poly([
    for (var k = 0; k < 10; k++)
      Offset(
        (k.isEven ? 1.05 : 0.45) * cos(-pi / 2 + k * pi / 5),
        (k.isEven ? 1.05 : 0.45) * sin(-pi / 2 + k * pi / 5),
      ),
  ]),
  4 => _poly([const Offset(0, -1.05), const Offset(0.8, 0), const Offset(0, 1.05), const Offset(-0.8, 0)]),
  5 =>
    (Path()
      ..addRect(const Rect.fromLTRB(-1, -0.3, 1, 0.3))
      ..addRect(const Rect.fromLTRB(-0.3, -1, 0.3, 1))),
  6 => (Path()..addRect(const Rect.fromLTRB(-1.05, -0.35, 1.05, 0.35))),
  7 => _poly([for (var k = 0; k < 6; k++) Offset(cos(k * pi / 3), sin(k * pi / 3))]),
  _ =>
    (Path()
      ..moveTo(0, -1.05)
      ..cubicTo(0.3, -0.55, 0.85, -0.2, 0.85, 0.3)
      ..cubicTo(0.85, 0.9, -0.85, 0.9, -0.85, 0.3)
      ..cubicTo(-0.85, -0.2, -0.3, -0.55, 0, -1.05)),
};

Path _poly(List<Offset> p) => Path()..addPolygon(p, true);

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.s, this.g, Listenable repaint) : super(repaint: repaint);
  final _CoinSortPuzzleState s;
  final _Geo g;

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..color = AppColors.ink
    ..strokeJoin = StrokeJoin.round;

  @override
  bool shouldRepaint(_BoardPainter old) => old.g != g || old.s != s;

  double get _raise => g.d * 0.16;

  Offset _slot(int j, int i, double raise) {
    final r = g.rects[j];
    return Offset(r.center.dx, r.bottom - g.d * 0.3 - g.pitch * (i + 0.5) - raise);
  }

  Offset _float(int j, int i) => Offset(g.rects[j].center.dx, g.rects[j].top - g.d * 0.4 - i * g.d * 0.26 - _raise);

  /// Per-jar offset: selection raise, shake and the win hop.
  Offset _jarShift(int j) {
    var dx = 0.0, dy = 0.0;
    if (j == s._liftJar) dy -= s._lift * _raise;
    final st = s._ms - s._shakeAt;
    if (j == s._shakeJar && st < 320) dx = sin(st * 0.05) * g.d * 0.14 * (1 - st / 320);
    final w = s._winAt;
    if (w != null) {
      final u = ((s._ms - w) - j * 40) / 260;
      if (u > 0 && u < 1) dy -= sin(pi * u) * g.d * 0.3;
    }
    return Offset(dx, dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final jars = s._jars, f = s._flight;
    final lifted = <(int, int)>[]; // jar, count of coins drawn on the top layer
    for (var j = 0; j < jars.length; j++) {
      final shift = _jarShift(j);
      final base = g.rects[j].shift(Offset(shift.dx, 0));
      final body = base.shift(Offset(0, shift.dy));
      final hint = s._hint;
      if (hint != null && (hint.$1 == j || hint.$2 == j)) {
        _fill.color = hint.$1 == j ? AppColors.yellow : AppColors.green;
        canvas.drawRRect(_jar(body.inflate(g.d * 0.12)), _fill);
      }
      _fill.color = AppColors.ink;
      canvas.drawRRect(_jar(base.shift(Offset(0, 4))), _fill);
      _fill.color = AppColors.tint(AppColors.blue, 0.88);
      canvas.drawRRect(_jar(body), _fill);

      var shown = jars[j].length;
      if (f != null && f.to == j) {
        final landed = [
          for (var m = 0; m < f.k; m++)
            if (s._ms >= f.start + m * _staggerMs + _flightMs) m,
        ].length;
        shown = f.destBase + landed;
      }
      var lift = 0;
      if (f == null && j == s._liftJar && s._lift > 0.001 && shown > 0) lift = topRun(jars[j]);
      for (var i = 0; i < shown - lift; i++) {
        _coin(canvas, _slot(j, i, 0).translate(shift.dx, shift.dy), jars[j][i]);
      }
      if (lift > 0) lifted.add((j, lift));

      _fill.color = AppColors.card;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(body.left + g.d * 0.09, body.top + g.d * 0.34, g.d * 0.07, g.jh * 0.5),
          Radius.circular(g.d * 0.035),
        ),
        _fill,
      );
      _line.strokeWidth = AppSpace.outline;
      canvas.drawRRect(_jar(body), _line);
      final rim = Rect.fromLTWH(body.left - g.d * 0.07, body.top - g.d * 0.07, g.jw + g.d * 0.14, g.d * 0.17);
      _fill.color = AppColors.card;
      canvas.drawRRect(RRect.fromRectAndRadius(rim, Radius.circular(g.d * 0.08)), _fill);
      canvas.drawRRect(RRect.fromRectAndRadius(rim, Radius.circular(g.d * 0.08)), _line);

      final done = s._doneAt[j];
      if (done != null) {
        final u = Curves.easeOutBack.transform(((s._ms - done) / 220).clamp(0.0, 1.0));
        final lid = Rect.fromLTWH(
          body.left - g.d * 0.1,
          body.top - g.d * 0.4 - (1 - u) * g.d * 0.8,
          g.jw + g.d * 0.2,
          g.d * 0.38,
        );
        final c = jars[j].first;
        _fill.color = _coinColours[c];
        final rr = RRect.fromRectAndRadius(lid, Radius.circular(g.d * 0.12));
        canvas.drawRRect(rr, _fill);
        canvas.drawRRect(rr, _line);
        _mark(canvas, lid.center, g.d * 0.12, c);
      }
      if (s._hint != null && s._hint!.$2 == j) _arrow(canvas, body);
    }

    for (final (j, n) in lifted) {
      final shift = _jarShift(j), len = jars[j].length;
      for (var i = len - n; i < len; i++) {
        final a = _slot(j, i, 0).translate(shift.dx, 0), b = _float(j, i - (len - n)).translate(shift.dx, 0);
        _coin(canvas, Offset.lerp(a, b, Curves.easeOut.transform(s._lift.clamp(0.0, 1.0)))!, jars[j][i]);
      }
    }
    if (f != null) {
      for (var m = 0; m < f.k; m++) {
        final t = s._ms - f.start - m * _staggerMs;
        if (t >= _flightMs) continue;
        final from = _float(f.from, f.k - 1 - m);
        if (t <= 0) {
          _coin(canvas, from, f.colour);
          continue;
        }
        final u = Curves.easeInOutCubic.transform(t / _flightMs);
        final to = _slot(f.to, f.destBase + m, 0);
        final p = Offset.lerp(from, to, u)!;
        _coin(canvas, p.translate(0, -sin(pi * u) * g.d * 0.8), f.colour);
      }
    }
  }

  RRect _jar(Rect r) =>
      RRect.fromRectAndCorners(r, bottomLeft: Radius.circular(g.jw * 0.34), bottomRight: Radius.circular(g.jw * 0.34));

  void _arrow(Canvas canvas, Rect body) {
    final c = Offset(body.center.dx, body.top - g.d * 0.55);
    final p = Path()
      ..moveTo(c.dx - g.d * 0.22, c.dy - g.d * 0.16)
      ..lineTo(c.dx + g.d * 0.22, c.dy - g.d * 0.16)
      ..lineTo(c.dx, c.dy + g.d * 0.16)
      ..close();
    _fill.color = AppColors.green;
    canvas.drawPath(p, _fill);
    canvas.drawPath(p, _line);
  }

  void _coin(Canvas canvas, Offset c, int colour) {
    final w = g.d, h = g.d * 0.58, t = g.d * 0.1;
    final col = _coinColours[colour];
    _line.strokeWidth = 2;
    final edge = Rect.fromCenter(center: c.translate(0, t), width: w, height: h);
    _fill.color = Color.lerp(col, AppColors.ink, 0.4)!;
    canvas.drawOval(edge, _fill);
    canvas.drawOval(edge, _line);
    final top = Rect.fromCenter(center: c, width: w, height: h);
    _fill.color = col;
    canvas.drawOval(top, _fill);
    canvas.drawOval(top, _line);
    _mark(canvas, c, g.d * 0.15, colour);
  }

  void _mark(Canvas canvas, Offset c, double r, int colour) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(r);
    _fill.color = AppColors.on(_coinColours[colour]);
    canvas.drawPath(_markPath(colour), _fill);
    canvas.restore();
  }
}
