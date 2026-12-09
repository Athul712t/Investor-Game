import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investor_game/features/puzzles/puzzle_types.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_codec.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_levels.dart';
import 'package:investor_game/features/puzzles/unblock/unblock_logic.dart';

class _Missing extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw FlutterError('missing');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final file = File('assets/puzzles/unblock_levels.json');

  test('asset exists, is small, parses and holds levels 1 to 60', () {
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), lessThan(60 * 1024));
    final levels = parseUnblockLevels(file.readAsStringSync());
    expect(levels, isNotNull);
    expect(levels!.length, kPrecomputedLevels);
  });

  test('every precomputed board is valid, solvable, par is the BFS optimum, and matches the generator', () {
    final levels = parseUnblockLevels(file.readAsStringSync())!;
    for (var l = 1; l <= kPrecomputedLevels; l++) {
      final lv = levels[l - 1];
      final sol = solve(lv.blocks, lv.start);
      expect(sol, isNotNull, reason: 'level $l solvable');
      expect(sol!.length, lv.par, reason: 'level $l par');
      final (lo, hi) = UnblockLevel.band(l);
      expect(lv.par, inInclusiveRange(lo, hi), reason: 'level $l band');
      if (l % 10 == 1) {
        final g = UnblockLevel.generate(l, puzzleSeed('unblock', l));
        expect(lv.start, g.start, reason: 'level $l same board as generator');
        expect(lv.par, g.par);
      }
    }
  });

  test('levels above 60 cycle through 31 to 60', () {
    expect(mappedLevel(1), 1);
    expect(mappedLevel(60), 60);
    expect(mappedLevel(61), 31);
    expect(mappedLevel(62), 32);
    expect(mappedLevel(90), 60);
    expect(mappedLevel(91), 31);
    expect(mappedLevel(150), 60);
    for (var l = 61; l < 400; l++) {
      expect(mappedLevel(l), inInclusiveRange(31, 60));
    }
  });

  test('parser never throws and rejects broken input', () {
    expect(parseUnblockLevels(null), isNull);
    expect(parseUnblockLevels('not json'), isNull);
    expect(parseUnblockLevels('{"levels":[]}'), isNull);
    final good = parseUnblockLevels(file.readAsStringSync())!;
    final bad = encodeUnblockLevels(good).replaceFirst('"s":[', '"s":[9,');
    expect(parseUnblockLevels(bad), isNull);
  });

  test('missing asset falls back to the generator; loaded asset serves levels above 60 from 31 to 60', () async {
    UnblockLevels.reset();
    await UnblockLevels.load(_Missing());
    expect(UnblockLevels.ready, isTrue);
    final g = UnblockLevels.forLevel(3, puzzleSeed('unblock', 3));
    expect(g.start, UnblockLevel.generate(3, puzzleSeed('unblock', 3)).start);

    UnblockLevels.reset();
    await UnblockLevels.load();
    final a = UnblockLevels.forLevel(61, puzzleSeed('unblock', 61));
    final b = UnblockLevels.forLevel(31, puzzleSeed('unblock', 31));
    expect(a.start, b.start);
    expect(a.par, b.par);
    UnblockLevels.reset();
  });
}
