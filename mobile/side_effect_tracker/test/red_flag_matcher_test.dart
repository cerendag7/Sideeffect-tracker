import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:side_effect_tracker/logic/alert_rules.dart';
import 'package:side_effect_tracker/logic/red_flag_matcher.dart';

void main() {
  // Notes shared with the backend: both sides must give the same result.
  final file = File('../../backend/tests/red_flag_notes.json');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  for (final raw in json['notes'] as List<dynamic>) {
    final item = raw as Map<String, dynamic>;
    test('shared note: ${item['note']}', () {
      expect(redFlagsInNote(item['note'] as String), item['flags']);
    });
  }

  test("found words are the writer's own words", () {
    final hits =
        findRedFlags('Since 3 am my chset REALY hurts.\nAlso I can’t breathe');
    expect(hits.map((h) => h.found), ['chset REALY hurts', 'can’t breathe']);
  });

  test('a negated emergency still warns (safe side)', () {
    expect(redFlagsInNote('No chest pain today'), [chestPain]);
  });

  test('short words must be exact', () {
    expect(isSameWord('can', 'cant'), isFalse);
    expect(isSameWord('night', 'tight'), isFalse);
    expect(isSameWord('chset', 'chest'), isTrue);
  });
}
