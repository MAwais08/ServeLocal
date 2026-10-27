import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards against demo content creeping back into the shipped app: made-up
/// people, places and claims must come from real data or an empty state.
void main() {
  const banned = <String>[
    'Marcus',
    'Jenna',
    'Amara',
    'San Francisco',
    '142 Market',
    'MockData',
    'Master Plumber',
    '5,000+',
    'postcode',
    'Mum’s',
  ];

  test('lib/ contains no banned demo literals', () {
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final word in banned) {
          if (lines[i].contains(word)) hits.add('${entity.path}:${i + 1}: $word');
        }
      }
    }
    expect(hits, isEmpty, reason: 'Replace with real data or an empty state:\n${hits.join('\n')}');
  });
}
