import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'link_dots_logic.dart';

const _pink = Color(0xFFFF6FB5);
const _colours = [
  AppColors.red,
  AppColors.blue,
  AppColors.green,
  AppColors.yellow,
  AppColors.orange,
  AppColors.teal,
  _pink,
];

/// Link the Dots. Drag from a dot to its twin; a move is one drag that connects a pair.
class LinkDotsPuzzle extends StatefulWidget {
  const LinkDotsPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<LinkDotsPuzzle> createState() => _LinkDotsPuzzleState();
}

class _LinkDotsPuzzleState extends State<LinkDotsPuzzle> with SingleTickerProviderStateMixin {
  late LinkDotsState _s;
  final _paint = ValueNotifier<int>(0);
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  Timer? _hintTimer, _winTimer;
  (int, List<int>)? _hint;
  Offset _finger = Offset.zero;
  double _cell = 1;
  int _lastCell = -1;
  bool _done = false;

  PuzzleController get _c => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _build();
    _c.onUndo = () {
      if (_done) return;
      _s.undo();
      _sync();
    };
    _c.onRestart = () {
      if (_done) return;
      _s.restart();
      _sync();
    };
    _c.onHint = _showHint;
  }

  void _build() {
    _s = LinkDotsState(generateLinkDots(widget.level.level, widget.level.seed));
    _c.moves.value = 0;
    _c.canUndo.value = false;
  }

  @override
  void didUpdateWidget(LinkDotsPuzzle old) {
    super.didUpdateWidget(old);
    if (old.level.level != widget.level.level) {
      _winTimer?.cancel();
      _hintTimer?.cancel();
      _hint = null;
      _done = false;
      _build();
    }
    if (!widget.level.active) _hintTimer?.cancel();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _winTimer?.cancel();
    _pulse.dispose();
    _paint.dispose();
    super.dispose();
  }

  void _sync() {
    _c.moves.value = _s.moves;
    _c.canUndo.value = _s.canUndo;
    _paint.value++;
  }

  void _showHint() {
    if (_done || !widget.level.active) return;
    _hint = _s.hint();
    _paint.value++;
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 1200), () {
      _hint = null;
      if (mounted) _paint.value++;
    });
  }

  int? _cellAt(Offset p) {
    final n = _s.board.n;
    final c = (p.dx / _cell).floor(), r = (p.dy / _cell).floor();
    return c < 0 || r < 0 || c >= n || r >= n ? null : r * n + c;
  }

  void _down(PointerDownEvent e) {
    if (_done || !widget.level.active) return;
    final cell = _cellAt(e.localPosition);
    if (cell == null || !_s.begin(cell)) return;
    _finger = e.localPosition;
    _lastCell = cell;
    _hint = null;
    Sound.play(Sfx.tick, volume: 0.5);
    Haptics.select();
    _paint.value++;
  }

  void _move(PointerMoveEvent e) {
    if (_s.activeColour == null) return;
    _finger = e.localPosition;
    final cell = _cellAt(e.localPosition);
    if (cell != null && cell != _lastCell) {
      _lastCell = cell;
      final c = _s.activeColour!;
      final was = _s.isConnected(c);
      if (_s.moveTo(cell) > 0) {
        Sound.play(Sfx.tick, volume: 0.4);
        if (!was && _s.isConnected(c)) {
          Sound.play(Sfx.merge);
          Haptics.light();
        }
      }
    }
    _paint.value++;
  }

  void _up(PointerEvent e) {
    if (_s.activeColour == null) return;
    final connected = _s.release();
    _lastCell = -1;
    _sync();
    if (connected && _s.solved) _win();
  }

  void _win() {
    _done = true;
    if (!context.reduceMotion) _pulse.forward(from: 0);
    _winTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) widget.level.onSolved(PuzzleOutcome(moves: _s.moves, par: _s.board.par));
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = (box.biggest.shortestSide - 2 * AppSpace.md).clamp(120.0, AppSpace.maxWidth);
      _cell = (side - 2 * AppSpace.outline) / _s.board.n;
      return Center(
        child: Semantics(
          label:
              'Link the Dots board. Drag from a dot to the dot of the same colour and mark. '
              '${_s.connectedCount} of ${_s.board.pairs} pairs linked.',
          child: ScaleTransition(
            scale: Tween(begin: 1.0, end: 1.05).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeOutBack)),
            child: Container(
              width: side,
              height: side,
              decoration: pieceDecoration(radius: 14),
              padding: const EdgeInsets.all(0),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
                child: RepaintBoundary(
                  child: CustomPaint(size: Size.square(_cell * _s.board.n), painter: _Painter(this, _paint)),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Painter extends CustomPainter {
  _Painter(this.o, ValueNotifier<int> repaint) : super(repaint: repaint);
  final _LinkDotsPuzzleState o;

  static final _p = Paint()
    ..isAntiAlias = true
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final _path = Path();
  static final _marks = List.generate(7, _mark);

  /// Unit-size (radius 1) marks, one per colour, so colour is never the only cue.
  static Path _mark(int i) {
    final p = Path();
    switch (i) {
      case 0: // ring
        p
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: Offset.zero, radius: 1))
          ..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.5));
      case 1: // square
        p.addRect(const Rect.fromLTRB(-0.9, -0.9, 0.9, 0.9));
      case 2: // triangle
        p.addPolygon(const [Offset(0, -1), Offset(1, 0.8), Offset(-1, 0.8)], true);
      case 3: // diamond
        p.addPolygon(const [Offset(0, -1.1), Offset(1.1, 0), Offset(0, 1.1), Offset(-1.1, 0)], true);
      case 4: // plus
        p
          ..addRect(const Rect.fromLTRB(-0.3, -1, 0.3, 1))
          ..addRect(const Rect.fromLTRB(-1, -0.3, 1, 0.3));
      case 5: // two bars
        p
          ..addRect(const Rect.fromLTRB(-1, -0.8, 1, -0.2))
          ..addRect(const Rect.fromLTRB(-1, 0.2, 1, 0.8));
      default: // dot
        p.addOval(Rect.fromCircle(center: Offset.zero, radius: 0.55));
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = o._s;
    final n = s.board.n;
    final cs = size.width / n;
    Offset ctr(int c) => Offset((c % n + 0.5) * cs, (c ~/ n + 0.5) * cs);

    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = AppColors.track;
    for (var i = 1; i < n; i++) {
      canvas.drawLine(Offset(i * cs, 0), Offset(i * cs, size.height), _p);
      canvas.drawLine(Offset(0, i * cs), Offset(size.width, i * cs), _p);
    }

    void stroke(List<int> cells, Color fill, {Offset? tip, bool guide = false}) {
      if (cells.isEmpty) return;
      _path
        ..reset()
        ..moveTo(ctr(cells.first).dx, ctr(cells.first).dy);
      for (var i = 1; i < cells.length; i++) {
        _path.lineTo(ctr(cells[i]).dx, ctr(cells[i]).dy);
      }
      if (tip != null) _path.lineTo(tip.dx, tip.dy);
      if (cells.length == 1 && tip == null) return;
      final w = cs * (guide ? 0.3 : 0.42);
      _p
        ..style = PaintingStyle.stroke
        ..strokeWidth = w + (guide ? 4 : 6)
        ..color = AppColors.ink;
      canvas.drawPath(_path, _p);
      _p
        ..strokeWidth = w
        ..color = guide ? AppColors.tint(fill, 0.55) : fill;
      canvas.drawPath(_path, _p);
    }

    final hint = o._hint;
    if (hint != null) stroke(hint.$2, _colours[hint.$1], guide: true);
    for (var i = 0; i < s.board.pairs; i++) {
      Offset? tip;
      if (s.activeColour == i && !s.isConnected(i)) {
        final h = ctr(s.paths[i].last);
        final d = o._finger - h;
        final m = cs * 0.4;
        tip = h + Offset(d.dx.clamp(-m, m), d.dy.clamp(-m, m));
      }
      stroke(s.paths[i], _colours[i], tip: tip);
    }

    for (var i = 0; i < s.board.pairs; i++) {
      for (final c in [s.board.ends[i].$1, s.board.ends[i].$2]) {
        final at = ctr(c);
        final r = cs * 0.34;
        _p
          ..style = PaintingStyle.fill
          ..color = _colours[i];
        canvas.drawCircle(at, r, _p);
        _p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.ink;
        canvas.drawCircle(at, r, _p);
        _p
          ..style = PaintingStyle.fill
          ..color = AppColors.ink;
        canvas
          ..save()
          ..translate(at.dx, at.dy)
          ..scale(r * 0.5)
          ..drawPath(_marks[i], _p)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Painter old) => false;
}
