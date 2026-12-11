import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

TrackerRecord _r(String id, String kind, int minutes) => TrackerRecord(
  id: id,
  kind: kind,
  data: jsonEncode({'n': minutes}),
  createdAt: DateTime(2026, 1, 1).add(Duration(minutes: minutes)),
  modifiedAt: DateTime(2026, 1, 1),
);

Future<void> _settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('a write to one kind does not notify watchers of other kinds', () async {
    final source = StreamController<List<TrackerRecord>>();
    final c = ProviderContainer(overrides: [trackerRecordsProvider.overrideWith((ref) => source.stream)]);
    addTearDown(c.dispose);
    addTearDown(source.close);

    var moodNotifies = 0, sleepNotifies = 0;
    c.listen(trackerKindProvider('mood'), (_, _) => moodNotifies++);
    c.listen(trackerKindProvider('sleep'), (_, _) => sleepNotifies++);

    final a = _r('a', 'mood', 1), b = _r('b', 'mood', 2), s1 = _r('s1', 'sleep', 3);
    source.add([a, b, s1]);
    await _settle();
    expect(c.read(trackerKindProvider('mood')).value!.map((r) => r.id), ['b', 'a']);
    final moodBefore = moodNotifies;
    final sleepBefore = sleepNotifies;
    final firstMoodList = c.read(trackerKindProvider('mood')).value;

    // Same mood objects, a new sleep record.
    source.add([a, b, s1, _r('s2', 'sleep', 4)]);
    await _settle();
    expect(moodNotifies, moodBefore, reason: 'mood list unchanged');
    expect(identical(c.read(trackerKindProvider('mood')).value, firstMoodList), isTrue);
    expect(c.read(trackerKindProvider('sleep')).value!.map((r) => r.id), ['s2', 's1']);
    expect(sleepNotifies, sleepBefore + 1, reason: "sleep=$sleepNotifies mood=$moodNotifies");

    // A changed mood record does notify.
    source.add([a, _r('b', 'mood', 9), s1]);
    await _settle();
    expect(moodNotifies, moodBefore + 1);
    expect(c.read(trackerKindProvider('missing')).value, isEmpty);
  });
}
