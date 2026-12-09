import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../puzzle_types.dart';
import 'sudoku_logic.dart';

const _names = ['coin', 'bar', 'gem', 'bag', 'star', 'shield'];
const _colors = [AppColors.yellow, AppColors.orange, AppColors.blue, AppColors.green, AppColors.red, AppColors.teal];

/// Mini Sudoku. A move is one placement or clear by the player (hint fills are free and uncounted).
class SudokuPuzzle extends StatefulWidget {
  const SudokuPuzzle({super.key, required this.level});
  final PuzzleLevel level;

  @override
  State<SudokuPuzzle> createState() => _SudokuPuzzleState();
}

class _Step {
  const _Step(this.cell, this.before, this.counted);
  final int cell, before;
  final bool counted;
}

class _SudokuPuzzleState extends State<SudokuPuzzle> with SingleTickerProviderStateMixin {
  late SudokuBoard _b = generateSudoku(widget.level.level, widget.level.seed);
  late List<int> _grid = List.of(_b.givens);
  final _history = <_Step>[];
  late final _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  Set<int> _flashing = {};
  int? _sel, _hint, _down;
  bool _done = false;
  int _moves = 0;
  Timer? _timer;

  PuzzleController get _c => widget.level.controller;

  @override
  void initState() {
    super.initState();
    _c.onUndo = _undo;
    _c.onHint = _useHint;
    _c.onRestart = _restart;
  }

  @override
  void didUpdateWidget(SudokuPuzzle old) {
    super.didUpdateWidget(old);
    if (old.level.level != widget.level.level) {
      _b = generateSudoku(widget.level.level, widget.level.seed);
      _restart();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _flash.dispose();
    super.dispose();
  }

  void _sync() {
    _c.moves.value = _moves;
    _c.canUndo.value = _history.isNotEmpty && !_done;
  }

  void _restart() {
    _timer?.cancel();
    _flash.stop();
    setState(() {
      _grid = List.of(_b.givens);
      _history.clear();
      _flashing = {};
      _sel = _hint = _down = null;
      _done = false;
      _moves = 0;
    });
    _sync();
  }

  void _undo() {
    if (_done || _history.isEmpty) return;
    final s = _history.removeLast();
    setState(() {
      _grid[s.cell] = s.before;
      _sel = s.cell;
      _hint = null;
      if (s.counted) _moves--;
    });
    _sync();
  }

  void _tapCell(int i) {
    if (_done || _b.givens[i] != 0) return;
    Haptics.select();
    setState(() {
      _sel = i;
      _hint = null;
    });
  }

  void _place(int v) {
    final i = _sel;
    if (_done || i == null) return;
    _set(i, _grid[i] == v ? 0 : v, true); // the same symbol again clears
  }

  void _set(int i, int v, bool counted) {
    if (_grid[i] == v) return;
    _history.add(_Step(i, _grid[i], counted));
    _grid[i] = v;
    if (counted) _moves++;
    _hint = null;
    final solved = sudokuSolved(_grid, _b.n, _b.boxR, _b.boxC);
    final units = v == 0 ? <int>{} : sudokuCompletedUnits(_grid, _b.n, _b.boxR, _b.boxC, i);
    Sound.play(solved ? Sfx.perfect : Sfx.tick);
    Haptics.select();
    if (solved || units.isNotEmpty) {
      _flashing = solved ? {for (var k = 0; k < _grid.length; k++) k} : units;
      if (!context.reduceMotion) _flash.forward(from: 0);
    }
    if (solved) {
      _done = true;
      _sel = null;
      _timer = Timer(const Duration(milliseconds: 400), () {
        if (mounted) widget.level.onSolved(PuzzleOutcome(moves: _moves, par: _b.par));
      });
    }
    setState(() {});
    _sync();
  }

  /// First tap highlights the cell (and its row, column, box); a second tap on the same cell fills it.
  void _useHint() {
    if (_done) return;
    final t = sudokuHintCell(_b, _grid);
    if (t == null) return;
    if (_hint == t) {
      _set(t, _b.solution[t], false);
    } else {
      Haptics.select();
      setState(() {
        _hint = t;
        _sel = t;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final conflicts = sudokuConflicts(_grid, _b.n, _b.boxR, _b.boxC);
    final focus = _sel ?? _hint;
    final related = focus == null ? const <int>{} : {focus, ..._b.peers(focus)};
    return LayoutBuilder(
      builder: (context, box) {
        const palH = 60.0, gap = 8.0;
        // 5px of outline plus 4px of hard shadow sit around the board
        final side = math.min(math.min(box.maxWidth - 6, box.maxHeight - palH - gap - 10), 460.0);
        final palW = math.min(box.maxWidth, 460.0);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildBoard(side, conflicts, related),
              const SizedBox(height: gap),
              SizedBox(width: palW, height: palH, child: _buildPalette()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBoard(double side, Set<int> conflicts, Set<int> related) {
    final n = _b.n;
    const boxGap = 5.0, g = 3.0, pad = 8.0;
    final xs = n ~/ _b.boxC - 1, ys = n ~/ _b.boxR - 1;
    final s = math.min(
      (side - pad * 2 - (n - 1) * g - xs * boxGap) / n,
      (side - pad * 2 - (n - 1) * g - ys * boxGap) / n,
    );
    final w = n * s + (n - 1) * g + xs * boxGap, h = n * s + (n - 1) * g + ys * boxGap;
    return Container(
      padding: const EdgeInsets.all(pad),
      decoration: pieceDecoration(fill: AppColors.track, radius: 16, depth: 4),
      child: SizedBox(
        width: w,
        height: h,
        child: AnimatedBuilder(
          animation: _flash,
          builder: (context, _) {
            final pulse = _flash.isAnimating ? math.sin(math.pi * _flash.value) : 0.0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < n * n; i++)
                  Positioned(
                    left: (i % n) * (s + g) + ((i % n) ~/ _b.boxC) * boxGap,
                    top: (i ~/ n) * (s + g) + ((i ~/ n) ~/ _b.boxR) * boxGap,
                    width: s,
                    height: s,
                    child: _cell(i, s, conflicts.contains(i), related.contains(i), _flashing.contains(i) ? pulse : 0),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cell(int i, double s, bool conflict, bool related, double pulse) {
    final given = _b.givens[i] != 0, v = _grid[i];
    final selected = i == _sel, hinted = i == _hint, down = i == _down;
    var fill = given
        ? AppColors.paperDeep
        : hinted
        ? AppColors.green
        : selected
        ? AppColors.yellow
        : related
        ? AppColors.paper
        : AppColors.card;
    if (pulse > 0) fill = Color.lerp(fill, AppColors.yellow, pulse)!;
    final dy = given || down ? 0.0 : (selected ? -2.0 : 0.0);
    final r = i ~/ _b.n, c = i % _b.n;
    return Semantics(
      button: !given,
      label:
          'Row ${r + 1}, column ${c + 1}, ${v == 0 ? 'empty' : _names[v - 1]}${given ? ', given' : ''}'
          '${conflict ? ', clashes' : ''}',
      excludeSemantics: true,
      onTap: given ? null : () => _tapCell(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: given || _done
            ? null
            : (_) {
                _down = i;
                _tapCell(i);
              },
        onTapUp: (_) => setState(() => _down = null),
        onTapCancel: () => setState(() => _down = null),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          transform: Matrix4.translationValues(0, dy, 0),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: conflict ? AppColors.orange : AppColors.ink, width: conflict ? 4 : 2),
            boxShadow: given || down ? null : [BoxShadow(color: AppColors.ink, offset: Offset(0, selected ? 3 : 2))],
          ),
          child: v == 0
              ? null
              : given
              ? SudokuSymbol(kind: v - 1, size: s)
              : TweenAnimationBuilder<double>(
                  key: ValueKey(v),
                  tween: Tween(begin: context.reduceMotion ? 1 : 0.5, end: 1),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  builder: (_, t, child) => Transform.scale(scale: t, child: child),
                  child: SudokuSymbol(kind: v - 1, size: s),
                ),
        ),
      ),
    );
  }

  Widget _buildPalette() {
    final cur = _sel == null ? 0 : _grid[_sel!];
    return Row(
      children: [
        for (var k = 0; k < _b.n; k++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _PaletteButton(
                label: 'Place ${_names[k]}',
                fill: cur == k + 1 ? AppColors.yellow : AppColors.card,
                onTap: _sel == null ? null : () => _place(k + 1),
                child: SudokuSymbol(kind: k, size: 40),
              ),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _PaletteButton(
              label: 'Erase',
              fill: AppColors.paperDeep,
              onTap: _sel == null || _grid[_sel!] == 0 ? null : () => _place(_grid[_sel!]),
              child: const Icon(Icons.backspace_rounded, color: AppColors.ink, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

class _PaletteButton extends StatefulWidget {
  const _PaletteButton({required this.label, required this.fill, required this.onTap, required this.child});
  final String label;
  final Color fill;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_PaletteButton> createState() => _PaletteButtonState();
}

class _PaletteButtonState extends State<_PaletteButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: on
            ? (_) {
                setState(() => _down = false);
                widget.onTap!();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 60),
            constraints: const BoxConstraints(minHeight: 46),
            transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
            decoration: pieceDecoration(fill: widget.fill, radius: 12, depth: _down ? 0 : 4),
            alignment: Alignment.center,
            child: Opacity(opacity: on ? 1 : 0.45, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// A painted pictogram with its number in the top-left corner.
class SudokuSymbol extends StatelessWidget {
  const SudokuSymbol({super.key, required this.kind, required this.size});
  final int kind;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _SymbolPainter(kind)),
        Positioned(
          left: 4,
          top: 1,
          child: Text(
            '${kind + 1}',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontSize: size < 46 ? 10 : 12,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              height: 1.1,
            ),
          ),
        ),
      ],
    ),
  );
}

class _SymbolPainter extends CustomPainter {
  _SymbolPainter(this.kind)
    : _fill = Paint()..color = _colors[kind],
      _ink = Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
  final int kind;
  final Paint _fill, _ink;

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width, size.height) * 0.86;
    canvas.translate(size.width - u - size.width * 0.04, size.height - u - size.height * 0.04);
    final w = math.max(1.6, u * 0.07);
    _ink.strokeWidth = w;
    Offset p(double x, double y) => Offset(x * u, y * u);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
    void shape(Path path) {
      canvas.drawPath(path, _fill);
      canvas.drawPath(path, _ink);
    }

    void line(Offset a, Offset b, [double f = 0.7]) {
      _ink.strokeWidth = w * f;
      canvas.drawLine(a, b, _ink);
      _ink.strokeWidth = w;
    }

    switch (kind) {
      case 0: // coin
        shape(Path()..addOval(Rect.fromCircle(center: p(.5, .5), radius: u * .4)));
        canvas.drawCircle(p(.5, .5), u * .22, _ink..strokeWidth = w * .7);
      case 1: // bar
        shape(poly([p(.04, .78), p(.96, .78), p(.8, .32), p(.2, .32)]));
        line(p(.3, .55), p(.7, .55));
      case 2: // gem
        shape(poly([p(.5, .94), p(.06, .42), p(.24, .1), p(.76, .1), p(.94, .42)]));
        line(p(.06, .42), p(.94, .42));
        line(p(.5, .94), p(.36, .42));
        line(p(.5, .94), p(.64, .42));
      case 3: // bag
        shape(Path()..addOval(Rect.fromLTWH(.1 * u, .3 * u, .8 * u, .66 * u)));
        shape(poly([p(.34, .06), p(.66, .06), p(.58, .34), p(.42, .34)]));
        line(p(.38, .36), p(.62, .36), 1);
      case 4: // star
        shape(
          poly([
            for (var k = 0; k < 10; k++)
              p(
                .5 + (k.isEven ? .46 : .2) * math.cos(-math.pi / 2 + k * math.pi / 5),
                .54 + (k.isEven ? .46 : .2) * math.sin(-math.pi / 2 + k * math.pi / 5),
              ),
          ]),
        );
      default: // shield
        shape(
          Path()
            ..moveTo(.12 * u, .1 * u)
            ..lineTo(.88 * u, .1 * u)
            ..lineTo(.88 * u, .5 * u)
            ..quadraticBezierTo(.88 * u, .8 * u, .5 * u, .96 * u)
            ..quadraticBezierTo(.12 * u, .8 * u, .12 * u, .5 * u)
            ..close(),
        );
        line(p(.5, .24), p(.5, .8));
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter old) => old.kind != kind;
}
