import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'unblock_levels.dart';
import 'unblock_logic.dart';

/// Unblock the Vault: slide blocks along their lanes until the gold bar can leave through the exit.
/// A move is one drag that ends on a different cell than it began (any distance); a drag that returns to the
/// start cell counts as zero. One undo history entry per counted move.
class UnblockPuzzle extends StatefulWidget {
  const UnblockPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<UnblockPuzzle> createState() => _UnblockPuzzleState();
}

class _Repaint extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _UnblockPuzzleState extends State<UnblockPuzzle> with SingleTickerProviderStateMixin {
  static const _frame = 14.0;

  late UnblockLevel _lv;
  bool _ready = false; // false only while the precomputed levels asset is still loading (a frame or two)
  late List<int> _pos;
  late List<double> _vis, _vel, _tgt;
  final _hist = <List<int>>[];
  final _repaint = _Repaint();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Timer? _doneTimer;

  int _drag = -1, _lo = 0, _hi = 0, _version = 0;
  double _p0 = 0;
  Offset _down = Offset.zero;
  Slide? _hint;
  bool _noHint = false, _won = false, _exiting = false, _reduce = false;
  double _cell = 50;
  Offset _origin = Offset.zero;

  PuzzleController get _ctl => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _wire();
    if (UnblockLevels.ready) {
      _load();
      _ready = true;
    } else {
      UnblockLevels.load().then((_) {
        if (!mounted) return;
        _load();
        setState(() => _ready = true);
      });
    }
    _ticker.muted = !widget.level.active;
  }

  void _wire() {
    _ctl.onUndo = _undo;
    _ctl.onHint = _showHint;
    _ctl.onRestart = _restart;
  }

  void _load() {
    _lv = UnblockLevels.forLevel(widget.level.level, widget.level.seed);
    _pos = List.of(_lv.start);
    _vis = [for (final p in _pos) p.toDouble()];
    _tgt = List.of(_vis);
    _vel = List.filled(_pos.length, 0);
    _hist.clear();
    _drag = -1;
    _hint = null;
    _noHint = _won = _exiting = false;
    _doneTimer?.cancel();
    _sync();
  }

  void _sync() {
    _version++;
    _ctl.moves.value = _hist.length;
    _ctl.canUndo.value = _hist.isNotEmpty;
  }

  @override
  void didUpdateWidget(UnblockPuzzle old) {
    super.didUpdateWidget(old);
    if (old.level.controller != _ctl) _wire();
    if (_ready && (old.level.level != widget.level.level || old.level.puzzleId != widget.level.puzzleId)) {
      _load();
      _repaint.ping();
    }
    _ticker.muted = !widget.level.active;
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  // Spring physics: slightly under-damped for the snap, slower for the gold bar leaving.
  void _tick(Duration e) {
    final dt = min(0.05, (e - _last).inMicroseconds / 1e6);
    _last = e;
    var moving = false;
    for (var i = 0; i < _vis.length; i++) {
      if (i == _drag) continue;
      final exit = _exiting && i == 0;
      final k = exit ? 90.0 : 420.0, c = exit ? 16.0 : 26.0;
      if ((_tgt[i] - _vis[i]).abs() < 0.002 && _vel[i].abs() < 0.02) {
        _vis[i] = _tgt[i];
        _vel[i] = 0;
        continue;
      }
      moving = true;
      const n = 4;
      final h = dt / n;
      for (var s = 0; s < n; s++) {
        _vel[i] += (k * (_tgt[i] - _vis[i]) - c * _vel[i]) * h;
        _vis[i] += _vel[i] * h;
      }
    }
    _repaint.ping();
    if (!moving) _ticker.stop();
  }

  void _kick() {
    if (_reduce) {
      for (var i = 0; i < _vis.length; i++) {
        _vis[i] = _tgt[i];
        _vel[i] = 0;
      }
      _repaint.ping();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  Rect _cellRect(int i, double v) {
    final b = _lv.blocks[i];
    final c = _cell;
    return b.horizontal
        ? Rect.fromLTWH(_origin.dx + v * c, _origin.dy + b.lane * c, b.len * c, c)
        : Rect.fromLTWH(_origin.dx + b.lane * c, _origin.dy + v * c, c, b.len * c);
  }

  int _hit(Offset p) {
    for (var i = _lv.blocks.length - 1; i >= 0; i--) {
      if (_cellRect(i, _vis[i]).contains(p)) return i;
    }
    return -1;
  }

  void _down_(DragDownDetails d) {
    if (_won) return;
    final i = _hit(d.localPosition);
    if (i < 0) return;
    _drag = i;
    _down = d.localPosition;
    _p0 = _vis[i];
    _vel[i] = 0;
    final range = slideRange(_lv.blocks, _pos, i);
    _lo = range.$1;
    _hi = range.$2;
    _hint = null;
    _noHint = false;
    _version++;
    _repaint.ping();
    setState(() {});
  }

  void _update(DragUpdateDetails d) {
    if (_drag < 0) return;
    final delta = d.localPosition - _down;
    final along = (_lv.blocks[_drag].horizontal ? delta.dx : delta.dy) / _cell;
    _vis[_drag] = (_p0 + along).clamp(_lo.toDouble(), _hi.toDouble());
    _repaint.ping();
  }

  void _release() {
    final i = _drag;
    if (i < 0) return;
    _drag = -1;
    final t = _vis[i].round().clamp(_lo, _hi);
    _tgt[i] = t.toDouble();
    if (t != _pos[i]) {
      _hist.add(List.of(_pos));
      _pos[i] = t;
      Sound.play(Sfx.tick);
      Haptics.select();
      _sync();
    }
    _kick();
    if (isSolved(_pos)) _win();
    setState(() {});
  }

  void _win() {
    _won = true;
    Sound.play(Sfx.perfect);
    Haptics.medium();
    final t = _reduce ? 250 : 750;
    _doneTimer = Timer(Duration(milliseconds: t), () {
      if (mounted) widget.level.onSolved(PuzzleOutcome(moves: _hist.length, par: _lv.par));
    });
    _exiting = true;
    _tgt[0] = kVaultSize + 0.6;
    _kick();
  }

  void _undo() {
    if (!_ready) return;
    if (_won || _hist.isEmpty) return;
    _drag = -1;
    _pos = _hist.removeLast();
    for (var i = 0; i < _pos.length; i++) {
      _tgt[i] = _pos[i].toDouble();
    }
    _hint = null;
    _noHint = false;
    Sound.play(Sfx.tick);
    _sync();
    _kick();
    setState(() {});
  }

  void _restart() {
    if (!_ready) return;
    _doneTimer?.cancel();
    _drag = -1;
    _pos = List.of(_lv.start);
    _hist.clear();
    _hint = null;
    _noHint = _won = _exiting = false;
    for (var i = 0; i < _pos.length; i++) {
      _tgt[i] = _pos[i].toDouble();
    }
    _sync();
    _kick();
    setState(() {});
  }

  /// Re-runs the search from the current board and points at the first slide of an optimal solution.
  void _showHint() {
    if (!_ready || _won) return;
    final path = solve(_lv.blocks, _pos, cap: 80000);
    _hint = (path == null || path.isEmpty) ? null : path.first;
    _noHint = _hint == null;
    _version++;
    _repaint.ping();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _reduce = context.reduceMotion;
    if (!_ready) return const Center(child: _SettingUp());
    return LayoutBuilder(
      builder: (context, box) {
        final pad = _frame + 8;
        final s = max(120.0, min(box.maxWidth - 2 * pad, min(box.maxHeight - 2 * pad, 560.0)));
        _cell = s / kVaultSize;
        _origin = Offset((box.maxWidth - s) / 2, (box.maxHeight - s) / 2);
        return Semantics(
          label: 'Vault board. Slide the blocks so the gold bar can reach the green exit.',
          child: Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onPanDown: _down_,
                onPanUpdate: _update,
                onPanEnd: (_) => _release(),
                onPanCancel: _release,
                child: CustomPaint(size: Size(box.maxWidth, box.maxHeight), painter: _VaultPainter(this)),
              ),
              if (_noHint)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 6,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: pieceDecoration(fill: AppColors.card, radius: 999, depth: 3),
                      child: Text('No hint for this board. Try a move!', style: context.text.labelLarge),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VaultPainter extends CustomPainter {
  _VaultPainter(this.s) : _ver = s._version, super(repaint: s._repaint);
  final _UnblockPuzzleState s;
  final int _ver;

  // name, base, light, dark: wood, steel, then solid colours; gold is separate.
  static final _steel = Color.lerp(AppColors.inkDim, AppColors.card, 0.55)!;
  static final _pal = [
    for (final c in [AppColors.orange, _steel, AppColors.blue, AppColors.teal, AppColors.red])
      (c, Color.lerp(c, AppColors.card, 0.4)!, Color.lerp(c, AppColors.ink, 0.35)!),
  ];
  static final _gold = (
    AppColors.yellow,
    Color.lerp(AppColors.yellow, AppColors.card, 0.5)!,
    Color.lerp(AppColors.yellow, AppColors.ink, 0.3)!,
  );
  static final _fill = Paint();
  static final _ink = Paint()..color = AppColors.ink;
  static final _line = Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = AppSpace.outline
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  static final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _glyph = TextPainter(textDirection: TextDirection.ltr);
  static double _glyphSize = 0;

  @override
  void paint(Canvas canvas, Size size) {
    final c = s._cell, o = s._origin, n = kVaultSize * c;
    final floor = Rect.fromLTWH(o.dx, o.dy, n, n);
    final outer = floor.inflate(_UnblockPuzzleState._frame);

    // Door frame, floor, grid.
    final fr = RRect.fromRectAndRadius(outer, const Radius.circular(22));
    canvas.drawRRect(fr.shift(const Offset(0, AppSpace.depth)), _ink);
    canvas.drawRRect(fr, _fill..color = _steel);
    canvas.drawRRect(fr, _line);
    final fl = RRect.fromRectAndRadius(floor, const Radius.circular(8));
    canvas.drawRRect(fl, _fill..color = AppColors.paperDeep);
    _stroke
      ..color = AppColors.track
      ..strokeWidth = 2;
    for (var k = 1; k < kVaultSize; k++) {
      canvas.drawLine(Offset(o.dx + k * c, o.dy + 4), Offset(o.dx + k * c, o.dy + n - 4), _stroke);
      canvas.drawLine(Offset(o.dx + 4, o.dy + k * c), Offset(o.dx + n - 4, o.dy + k * c), _stroke);
    }
    canvas.drawRRect(fl, _line);
    _fill.color = AppColors.paperDeep;
    for (final p in [outer.topLeft, outer.topRight, outer.bottomLeft, outer.bottomRight]) {
      final q = Offset(p.dx + (p.dx == outer.left ? 9 : -9), p.dy + (p.dy == outer.top ? 9 : -9));
      canvas.drawCircle(q, 3.5, _fill);
      canvas.drawCircle(q, 3.5, _line..strokeWidth = 1.5);
    }
    _line.strokeWidth = AppSpace.outline;

    // Exit gap on the right edge of row 2, lit green.
    final gap = Rect.fromLTRB(
      floor.right - 2,
      floor.top + kGoldLane * c + 4,
      outer.right + 1,
      floor.top + (kGoldLane + 1) * c - 4,
    );
    canvas.drawRect(gap, _fill..color = AppColors.green);
    canvas.drawRect(gap, _line);
    _stroke
      ..color = AppColors.ink
      ..strokeWidth = 3;
    final mid = gap.center.dy, cx = outer.right - _UnblockPuzzleState._frame / 2;
    final chev = Path()
      ..moveTo(cx - 3, mid - 7)
      ..lineTo(cx + 3, mid)
      ..lineTo(cx - 3, mid + 7);
    canvas.drawPath(chev, _stroke);

    // Hint ghost under the blocks.
    final hint = s._hint;
    if (hint != null) {
      final r = _inset(s._cellRect(hint.$1, hint.$2.toDouble()));
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(10));
      canvas.drawRRect(rr, _fill..color = AppColors.tint(AppColors.green, 0.65));
      canvas.drawRRect(
        rr,
        _stroke
          ..color = AppColors.green
          ..strokeWidth = 4,
      );
    }

    for (var i = s._lv.blocks.length - 1; i >= 0; i--) {
      if (i != s._drag) _block(canvas, i, c, outer);
    }
    if (s._drag >= 0) _block(canvas, s._drag, c, outer);
    if (hint != null) {
      final rr = RRect.fromRectAndRadius(
        _inset(s._cellRect(hint.$1, s._vis[hint.$1])).inflate(3),
        const Radius.circular(13),
      );
      canvas.drawRRect(
        rr,
        _stroke
          ..color = AppColors.green
          ..strokeWidth = 4,
      );
    }
  }

  Rect _inset(Rect r) => r.deflate(3);

  void _block(Canvas canvas, int i, double c, Rect outer) {
    final b = s._lv.blocks[i];
    final lifted = i == s._drag;
    final (base, light, dark) = i == 0 ? _gold : _pal[(i - 1) % _pal.length];
    var r = _inset(s._cellRect(i, s._vis[i]));
    if (lifted) r = r.shift(const Offset(0, -2));
    final clip = i == 0 && s._vis[0] > kGoldWin;
    if (clip) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, outer.right + 1, outer.bottom + 10));
    }
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(10));
    canvas.drawRRect(rr.shift(Offset(0, lifted ? 7 : 4)), _ink);
    canvas.drawRRect(rr, _fill..color = base);
    // Bevel strip along the top.
    final bevel = RRect.fromRectAndRadius(
      Rect.fromLTWH(r.left + 5, r.top + 4, r.width - 10, max(5, c * 0.16)),
      const Radius.circular(4),
    );
    canvas.drawRRect(bevel, _fill..color = light);
    if (i == 0) {
      final coin = Offset(r.left + c / 2 - 3, r.center.dy);
      canvas.drawCircle(coin, c * 0.3, _fill..color = dark);
      canvas.drawCircle(coin, c * 0.3, _line..strokeWidth = 2);
      canvas.drawCircle(coin, c * 0.21, _fill..color = base);
      if (_glyphSize != c) {
        _glyphSize = c;
        _glyph
          ..text = TextSpan(
            text: '₹',
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontWeight: FontWeight.w800,
              fontSize: c * 0.34,
              color: AppColors.ink,
              height: 1,
            ),
          )
          ..layout();
      }
      _glyph.paint(canvas, coin - Offset(_glyph.width / 2, _glyph.height / 2));
      final a = Offset(r.right - c * 0.5, r.center.dy);
      canvas.drawPath(
        Path()
          ..moveTo(a.dx - 5, a.dy - 9)
          ..lineTo(a.dx + 5, a.dy)
          ..lineTo(a.dx - 5, a.dy + 9),
        _stroke
          ..color = AppColors.ink
          ..strokeWidth = 4,
      );
    } else if (i % 5 == 1) {
      // Wood grain.
      _stroke
        ..color = dark
        ..strokeWidth = 2;
      for (final f in [0.45, 0.72]) {
        if (b.horizontal) {
          canvas.drawLine(
            Offset(r.left + 12, r.top + r.height * f),
            Offset(r.right - 12, r.top + r.height * f),
            _stroke,
          );
        } else {
          canvas.drawLine(
            Offset(r.left + r.width * f, r.top + 12),
            Offset(r.left + r.width * f, r.bottom - 12),
            _stroke,
          );
        }
      }
    } else {
      for (var k = 0; k < b.len; k++) {
        final p = b.horizontal
            ? Offset(r.left + (k + 0.5) * c - 3, r.center.dy + 3)
            : Offset(r.center.dx, r.top + (k + 0.5) * c - 3 + 3);
        canvas.drawCircle(p, 4, _fill..color = light);
        canvas.drawCircle(p, 4, _line..strokeWidth = 1.5);
      }
    }
    _line.strokeWidth = AppSpace.outline;
    canvas.drawRRect(rr, _line);
    if (clip) canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (var i = 0; i < s._lv.blocks.length; i++)
          CustomPainterSemantics(
            rect: s._cellRect(i, s._pos[i].toDouble()),
            properties: SemanticsProperties(
              textDirection: TextDirection.ltr,
              label: i == 0
                  ? 'Gold bar, slide it to the exit'
                  : 'Block ${s._lv.blocks[i].horizontal ? 'sliding left and right' : 'sliding up and down'}, ${s._lv.blocks[i].len} cells',
            ),
          ),
      ];

  @override
  bool shouldRepaint(_VaultPainter old) => true;

  @override
  bool shouldRebuildSemantics(_VaultPainter old) => old._ver != _ver;
}

/// Static card shown for a frame or two while the level asset loads (no animation, nothing keeps running).
class _SettingUp extends StatelessWidget {
  const _SettingUp();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
    decoration: pieceDecoration(),
    child: Text('Setting up the board', style: context.text.titleMedium),
  );
}
