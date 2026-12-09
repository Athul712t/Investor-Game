import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final data = jsonDecode(File('assets/content/pairs.json').readAsStringSync()) as Map<String, dynamic>;
  final pairs = (data['pairs'] as List).cast<Map<String, dynamic>>();

  test('has exactly 60 pairs', () {
    expect(pairs, hasLength(60));
  });

  test('terms and meanings are unique', () {
    final terms = pairs.map((p) => p['term'] as String).toList();
    final meanings = pairs.map((p) => p['meaning'] as String).toList();
    expect(terms.toSet(), hasLength(60));
    expect(meanings.toSet(), hasLength(60));
  });

  test('term and meaning lengths are within limits and non-empty', () {
    for (final p in pairs) {
      final term = p['term'] as String;
      final meaning = p['meaning'] as String;
      expect(term.trim(), isNotEmpty, reason: 'empty term');
      expect(meaning.trim(), isNotEmpty, reason: 'empty meaning for $term');
      expect(term.length, lessThanOrEqualTo(14), reason: 'term too long: $term');
      expect(meaning.length, lessThanOrEqualTo(28), reason: 'meaning too long for $term: $meaning');
    }
  });

  test('no term appears inside its own meaning', () {
    for (final p in pairs) {
      final term = (p['term'] as String).toLowerCase();
      final meaning = (p['meaning'] as String).toLowerCase();
      expect(meaning.contains(term), isFalse, reason: '"$term" appears in its meaning "$meaning"');
    }
  });
}
