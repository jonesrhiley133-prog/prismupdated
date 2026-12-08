import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_notifications.dart';

final _created = DateTime(2026, 1, 1);

TrackerRecord _r(String id, String kind, Map<String, Object?> f, {DateTime? at, DateTime? end}) =>
    TrackerRecord(
      id: id,
      kind: kind,
      title: '',
      occurredAt: at,
      endedAt: end,
      createdAt: _created,
      modifiedAt: _created,
    ).withFields(f);

final _job = Job(
  id: 'j1',
  name: 'Maple Grill',
  hourlyRateCents: 925,
  createdAt: _created,
  modifiedAt: _created,
);

WorkReminderInputs _inputs({
  Map<String, Object?> settings = const {},
  List<ScheduledShift> schedule = const [],
  List<WorkSession> sessions = const [],
  List<WorkSession> active = const [],
  List<TimeOff> timeOff = const [],
  List<Paycheck> paychecks = const [],
}) => WorkReminderInputs(
  settings: WorkSettings(_r('s', WorkKind.settings, settings)),
  schedule: schedule,
  metas: const {},
  active: active,
  sessions: sessions,
  jobs: [
    JobProfile(
      _job,
      _r('p1', WorkKind.job, {
        'job': 'j1',
        'pay': {'type': 'weekly', 'anchor': '2026-12-07', 'lag': 4},
      }),
    ),
  ],
  paychecks: paychecks,
  timeOff: timeOff,
);

void main() {
  // Tuesday, Dec 8 2026, 12:00.
  final now = DateTime(2026, 12, 8, 12);
  final shift = ScheduledShift(
    _r(
      'r1',
      WorkKind.schedule,
      {'job': 'j1', 'status': 'confirmed', 'freq': 'none'},
      at: DateTime(2026, 12, 9, 17),
      end: DateTime(2026, 12, 9, 21),
    ),
    jobRateCents: 925,
  );

  test('scheduled shifts use the job wage when they have none', () {
    expect(shift.ownRateCents, 0);
    expect(shift.rateCents, 925);
  });

  test('reminds before a shift and if clock-in is missed', () {
    final plan = planWorkReminders(_inputs(schedule: [shift]), now);
    final before = plan.firstWhere((p) => p.title == 'Shift coming up');
    expect(before.at, DateTime(2026, 12, 9, 16));
    expect(before.body, contains('Maple Grill'));
    final missed = plan.firstWhere((p) => p.title == 'Clock in?');
    expect(missed.at, DateTime(2026, 12, 9, 17, 15));
  });

  test('no missed clock-in reminder once clocked in', () {
    final w = WorkSession(
      id: 'w1',
      jobId: 'j1',
      startedAt: DateTime(2026, 12, 9, 16, 55),
      createdAt: _created,
      modifiedAt: _created,
    );
    final plan = planWorkReminders(_inputs(schedule: [shift], sessions: [w]), now);
    expect(plan.where((p) => p.title == 'Clock in?'), isEmpty);
  });

  test('respects settings that turn reminders off', () {
    final plan = planWorkReminders(
      _inputs(schedule: [shift], settings: {'rB': 0, 'rIn': false, 'rPay': false}),
      now,
    );
    expect(plan, isEmpty);
  });

  test('long shift reminder for a running session', () {
    final w = WorkSession(
      id: 'w1',
      jobId: 'j1',
      startedAt: DateTime(2026, 12, 8, 9),
      createdAt: _created,
      modifiedAt: _created,
    );
    final plan = planWorkReminders(_inputs(active: [w], settings: {'rPay': false}), now);
    expect(plan.single.title, 'Still clocked in');
    expect(plan.single.at, DateTime(2026, 12, 8, 19));
  });

  test('payday reminder skips periods already paid', () {
    final unpaid = planWorkReminders(_inputs(), now).where((p) => p.title == 'Payday').toList();
    // Week of Dec 7 pays Dec 17; next week pays Dec 24.
    expect(unpaid.map((p) => p.at), [DateTime(2026, 12, 17, 9), DateTime(2026, 12, 24, 9)]);
    final paid = planWorkReminders(
      _inputs(
        paychecks: [
          Paycheck(_r('c1', WorkKind.paycheck, {'job': 'j1', 'ps': '2026-12-07', 'actual': '2026-12-17'})),
        ],
      ),
      now,
    ).where((p) => p.title == 'Payday');
    expect(paid.map((p) => p.at), [DateTime(2026, 12, 24, 9)]);
  });

  test('time off reminder the day before', () {
    final t = TimeOff(
      _r(
        't1',
        WorkKind.timeOff,
        {'status': 'approved'},
        at: DateTime(2026, 12, 24),
        end: DateTime(2026, 12, 26),
      ),
    );
    final plan = planWorkReminders(_inputs(timeOff: [t], settings: {'rPay': false}), now);
    expect(plan.single.at, DateTime(2026, 12, 23, 9));
    expect(plan.single.body, contains('3 days'));
  });
}
