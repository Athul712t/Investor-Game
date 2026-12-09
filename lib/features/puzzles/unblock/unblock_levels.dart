import 'package:flutter/services.dart';

import 'unblock_codec.dart';
import 'unblock_logic.dart';

const unblockAsset = 'assets/puzzles/unblock_levels.json';

/// Precomputed Unblock levels, so the board appears at once instead of running the generator on the UI thread.
/// Regenerate with `dart run tool/gen_puzzle_levels.dart`.
class UnblockLevels {
  static List<UnblockLevel>? _levels;
  static bool _done = false;
  static Future<void>? _loading;

  /// True once a load finished, whether or not it found a usable asset.
  static bool get ready => _done;

  /// Loads the asset once; never throws. A missing or broken asset leaves the generator as the source.
  static Future<void> load([AssetBundle? bundle]) => _loading ??= () async {
    try {
      _levels = parseUnblockLevels(await (bundle ?? rootBundle).loadString(unblockAsset));
    } catch (_) {
      _levels = null;
    }
    _done = true;
  }();

  /// The board for [level]: the precomputed one when loaded, else the generator (current behaviour).
  static UnblockLevel forLevel(int level, int seed) {
    final l = _levels;
    return l != null ? l[mappedLevel(level) - 1] : UnblockLevel.forLevel(level, seed);
  }

  /// Test hook: forget what was loaded.
  static void reset() {
    _levels = null;
    _done = false;
    _loading = null;
  }
}
