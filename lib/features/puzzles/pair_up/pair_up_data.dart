import 'dart:convert';

import 'package:flutter/services.dart';

import 'pair_up_logic.dart';

const fallbackPairs = [
  PairData('NAV', 'Price of one fund unit'),
  PairData('SIP', 'A fixed amount, regularly'),
  PairData('AMC', 'Company that runs a fund'),
  PairData('Units', 'Your share of a fund'),
  PairData('Expense ratio', 'Yearly cost of the fund'),
  PairData('Exit load', 'Fee for leaving early'),
  PairData('Riskometer', "Shows a fund's risk level"),
  PairData('Inflation', 'Prices rising over time'),
];

/// Parses `{"pairs":[{"term","meaning"}]}`. Never throws: broken or too-small input gives [fallbackPairs].
List<PairData> parsePairs(String? source) {
  try {
    final list = (jsonDecode(source ?? '') as Map)['pairs'] as List;
    final seen = <String>{};
    final out = <PairData>[];
    for (final e in list) {
      final term = (e['term'] as String).trim(), meaning = (e['meaning'] as String).trim();
      if (term.isNotEmpty && meaning.isNotEmpty && seen.add(term)) out.add(PairData(term, meaning));
    }
    if (out.length >= 3) return out;
  } catch (_) {}
  return fallbackPairs;
}

Future<List<PairData>>? _cache;

/// Loads the pairs once; never throws.
Future<List<PairData>> loadPairs([AssetBundle? bundle]) => _cache ??= () async {
  try {
    return parsePairs(await (bundle ?? rootBundle).loadString('assets/content/pairs.json'));
  } catch (_) {
    return fallbackPairs;
  }
}();
