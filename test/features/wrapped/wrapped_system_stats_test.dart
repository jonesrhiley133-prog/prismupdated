import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/wrapped/wrapped_engine.dart';

WrapItem _front(String id, String member, DateTime a, int mins) => WrapItem(
  id: id,
  kind: 'front',
  at: a,
  memberId: member,
  value: mins,
  extra: {'end': a.add(Duration(minutes: mins)).millisecondsSinceEpoch},
);

void main() {
  final from = DateTime(2026, 3, 1);
  final to = DateTime(2026, 3, 8);
  final items = [
    _front('a', 'm1', DateTime(2026, 3, 2, 8), 120),
    // Overlaps 'a' by an hour: co-fronting.
    _front('b', 'm2', DateTime(2026, 3, 2, 9), 120),
    _front('c', 'm1', DateTime(2026, 3, 3, 20), 30),
    WrapItem(id: 's', kind: 'sleep', at: DateTime(2026, 3, 3, 23), value: 480),
    WrapItem(id: 'mo', kind: 'mood', at: DateTime(2026, 3, 4), memberId: 'm1', value: 4, extra: const {'emotions': ['calm']}),
    WrapItem(id: 'm2', kind: 'member', at: DateTime(2026, 3, 5), memberId: 'm2'),
  ];

  test('system stats: fronting, rhythm and check-ins', () {
    final cards = generateWrap(WrapInput(from: from, to: to, scope: const WrapScope(), items: items));
    final f = cards.firstWhere((c) => c.kind == 'systemFronting');
    expect(f.headline, '4h 30m fronted');
    expect(f.subtitle, 'across 3 fronting changes');
    final labels = {for (final i in f.items) i.$1: i.$2};
    expect(labels['Headmates who fronted'], '2');
    expect(labels['Co-fronting'], '1h');
    expect(labels['Longest stretch'], '2h');
    expect(labels['New headmates added'], '1');
    final r = cards.firstWhere((c) => c.kind == 'systemRhythm');
    expect(r.chart.firstWhere((c) => c.$1 == 'Morning').$2, 2);
    expect(r.chart.firstWhere((c) => c.$1 == 'Evening').$2, 1);
    final ch = cards.firstWhere((c) => c.kind == 'systemCheckins');
    expect(ch.headline, '1 mood check-in');
    expect(ch.items.map((i) => i.$1), containsAll(['Average mood', 'Felt calm', 'Sleep tracked', 'Average sleep']));
    expect(wrapCategoryOf('systemRhythm'), 'system');
  });

  test('a headmate recap counts only their fronting and never compares', () {
    final cards = generateWrap(
      WrapInput(from: from, to: to, scope: const WrapScope(type: 'member', ids: ['m1']), items: items),
    );
    final f = cards.firstWhere((c) => c.kind == 'systemFronting');
    expect(f.headline, '2h 30m fronted');
    expect(f.items.map((i) => i.$1), isNot(contains('Headmates who fronted')));
  });

  test('system stats can be left out', () {
    final cards = generateWrap(
      WrapInput(from: from, to: to, scope: const WrapScope(), items: items, categories: const {'music'}),
    );
    expect(cards.where((c) => c.kind.startsWith('system')), isEmpty);
  });
}
