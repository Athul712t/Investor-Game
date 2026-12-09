import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/link_dots/link_dots_logic.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';

LinkDotsBoard board(int level) => generateLinkDots(level, puzzleSeed('link_dots', level));

void main() {
  test('levels 1..60 are valid, solvable by construction and deterministic', () {
    for (var l = 1; l <= 60; l++) {
      final b = board(l);
      expect(b.pairs, inInclusiveRange(2, 7));
      expect(b.n, inInclusiveRange(4, 8));
      final seen = <int>{};
      for (var i = 0; i < b.pairs; i++) {
        final p = b.solution[i];
        expect(p.length, greaterThanOrEqualTo(3));
        expect((p.first, p.last), b.ends[i]);
        for (var k = 0; k < p.length; k++) {
          expect(seen.add(p[k]), isTrue, reason: 'overlap at level $l');
          if (k > 0) expect(neighbours(b.n, p[k - 1]), contains(p[k]));
        }
      }
      expect(b.solution, board(l).solution);
    }
    expect(board(1).n, 4);
    expect(board(1).pairs, 2);
    expect(board(40).n, 8);
  });

  test('drawing solutions solves the board', () {
    for (var l = 1; l <= 60; l += 7) {
      final b = board(l);
      final s = LinkDotsState(b);
      for (var i = 0; i < b.pairs; i++) {
        expect(s.begin(b.solution[i].first), isTrue);
        for (final c in b.solution[i].skip(1)) {
          s.moveTo(c);
        }
        expect(s.release(), isTrue);
      }
      expect(s.solved, isTrue);
      expect(s.moves, b.pairs);
    }
  });

  group('path editing', () {
    // 4x4, hand-built: A (0..3 row 0 ends at 0 and 3), B ends at 4 and 7, C ends 8 and 11.
    final b = LinkDotsBoard(
      4,
      [(0, 3), (4, 7), (8, 11)],
      [
        [0, 1, 2, 3],
        [4, 5, 6, 7],
        [8, 9, 10, 11],
      ],
    );

    test('unfinished drag is removed, dots block, back-drag shortens', () {
      final s = LinkDotsState(b)..begin(0);
      s.moveTo(2);
      expect(s.paths[0], [0, 1, 2]);
      s.moveTo(1);
      expect(s.paths[0], [0, 1]);
      s.moveTo(5);
      s.moveTo(4); // another colour's dot: blocked
      expect(s.paths[0].contains(4), isFalse);
      expect(s.release(), isFalse);
      expect(s.paths[0], isEmpty);
      expect(s.moves, 0);
    });

    test('cutting and erasing, undo and restart', () {
      final s = LinkDotsState(b);
      s.begin(4);
      s.moveTo(7);
      expect(s.release(), isTrue);
      expect(s.isConnected(1), isTrue);
      s.begin(0);
      s.moveTo(1);
      s.moveTo(5); // down through B's path cuts it
      expect(s.paths[1], isEmpty);
      for (final c in [6, 2, 3]) {
        s.moveTo(c);
      }
      expect(s.release(), isTrue);
      expect(s.moves, 2);
      s.begin(0); // redraw erases the old path
      expect(s.paths[0], [0]);
      s.release();
      expect(s.paths[0], isEmpty);
      s.undo();
      expect(s.isConnected(1), isTrue);
      expect(s.moves, 1);
      s.restart();
      expect(s.moves, 0);
      expect(s.canUndo, isFalse);
      expect(s.connectedCount, 0);
    });

    test('hint picks the shortest unconnected pair', () {
      final s = LinkDotsState(b);
      expect(s.hint()!.$1, 0);
      s.begin(0);
      s.moveTo(3);
      s.release();
      expect(s.hint()!.$1, 1);
    });
  });
}
