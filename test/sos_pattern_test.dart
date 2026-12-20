import 'package:boame/core/sos_pattern.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const patterns = {
    'police': ['up', 'up', 'up'],
    'fire': ['up', 'up', 'down'],
  };

  test('fires only after the exact three-press pattern', () async {
    final matches = <String>[];
    final matcher = SosPatternMatcher(
      patterns: patterns,
      onMatch: matches.add,
      confirmDelay: const Duration(milliseconds: 20),
    );
    matcher
      ..press('up')
      ..press('up')
      ..press('up');

    expect(matches, isEmpty, reason: 'must wait for a possible extra press');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(matches, ['police']);
    matcher.dispose();
  });

  test('a fourth press cancels the recognised three-press pattern', () async {
    final matches = <String>[];
    var cancelled = 0;
    final matcher = SosPatternMatcher(
      patterns: patterns,
      onMatch: matches.add,
      onCancel: () => cancelled++,
      confirmDelay: const Duration(milliseconds: 20),
    );
    matcher
      ..press('up')
      ..press('up')
      ..press('up')
      ..press('up');

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(matches, isEmpty);
    expect(cancelled, greaterThan(0));
    matcher.dispose();
  });

  test('the fourth press can complete a longer configured pattern', () async {
    final matches = <String>[];
    final matcher = SosPatternMatcher(
      patterns: const {
        'three': ['up', 'up', 'down'],
        'four': ['up', 'up', 'down', 'up'],
      },
      onMatch: matches.add,
      confirmDelay: const Duration(milliseconds: 20),
    );
    matcher
      ..press('up')
      ..press('up')
      ..press('down')
      ..press('up');

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(matches, ['four']);
    matcher.dispose();
  });

  test('an invalid sequence is discarded', () async {
    final matches = <String>[];
    var cancelled = 0;
    final matcher = SosPatternMatcher(
      patterns: patterns,
      onMatch: matches.add,
      onCancel: () => cancelled++,
      confirmDelay: const Duration(milliseconds: 20),
    );
    matcher
      ..press('down')
      ..press('down');

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(matches, isEmpty);
    expect(cancelled, greaterThan(0));
    matcher.dispose();
  });
}
