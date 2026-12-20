import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';

Map<DateTime, PatternDay> _days(int n, void Function(int i, PatternDay d) fill) => {
  for (var i = 0; i < n; i++) DateTime(2026, 1, 1 + i): (PatternDay()..also(fill, i)),
};

extension on PatternDay {
  void also(void Function(int, PatternDay) f, int i) => f(i, this);
}

void main() {
  test('short sleep followed by more switching is found', () {
    final days = _days(30, (i, d) {
      final short = i.isEven;
      d.sleepBefore = short ? 4.5 : 8;
      d.switches = short ? 6 : 2;
    });
    final p = findCrossPatterns(days);
    final hit = p.firstWhere((x) => x.split == PatternSplit.shortSleep && x.measure == PatternMeasure.switches);
    expect(hit.withValue, 6);
    expect(hit.withoutValue, 2);
    expect(hit.withDays, 15);
  });

  test('no pattern without enough days on both sides', () {
    final days = _days(30, (i, d) {
      d.sleepBefore = i < 3 ? 4 : 8;
      d.switches = i < 3 ? 9 : 1;
    });
    expect(findCrossPatterns(days).where((x) => x.split == PatternSplit.shortSleep), isEmpty);
  });

  test('small differences are not reported', () {
    final days = _days(30, (i, d) {
      d.sleepBefore = i.isEven ? 5 : 8;
      d.mood = i.isEven ? 3.1 : 3.2;
    });
    expect(findCrossPatterns(days), isEmpty);
  });

  test('missing data is never counted as zero', () {
    final days = _days(30, (i, d) {
      d.dissociation = i.isEven ? 1 : 0;
      d.mood = i.isEven ? 2 : (i % 3 == 0 ? null : 4);
    });
    final hit = findCrossPatterns(days).firstWhere((x) => x.split == PatternSplit.dissociation && x.measure == PatternMeasure.mood);
    expect(hit.withValue, 2);
    expect(hit.withoutValue, 4);
    expect(hit.withoutDays, 10);
  });
}
