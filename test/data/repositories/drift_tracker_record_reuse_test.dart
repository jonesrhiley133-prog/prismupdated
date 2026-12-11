import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/data/repositories/drift_tracker_record_repository.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('unchanged rows keep the same record object between emissions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftTrackerRecordRepository(db.trackerRecordsDao, null);
    final t = DateTime(2026, 1, 1);
    await repo.create(TrackerRecord(id: 'a', kind: 'mood', data: '{"x":1}', createdAt: t, modifiedAt: t));

    final emissions = <List<TrackerRecord>>[];
    final sub = repo.watchAll().listen(emissions.add);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await repo.create(TrackerRecord(id: 'b', kind: 'sleep', createdAt: t, modifiedAt: t));
    await pumpEventQueue();
    final a1 = emissions.first.singleWhere((r) => r.id == 'a');
    final a2 = emissions.last.singleWhere((r) => r.id == 'a');
    expect(emissions.length, greaterThanOrEqualTo(2));
    expect(identical(a1, a2), isTrue);

    // An edit produces a new object with the new data.
    await repo.update(a2.copyWith(data: '{"x":2}', modifiedAt: t.add(const Duration(minutes: 1))));
    await pumpEventQueue();
    final a3 = emissions.last.singleWhere((r) => r.id == 'a');
    expect(identical(a2, a3), isFalse);
    expect(a3.integer('x'), 2);
  });
}
