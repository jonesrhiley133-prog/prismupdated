import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/school/hub/school_classes.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_notifications.dart';
import 'package:prism_plurality/features/school/hub/school_progress.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

final _t = DateTime(2026, 3, 2); // a Monday

TrackerRecord _r(
  String id,
  String kind, {
  String? parent,
  String title = '',
  DateTime? at,
  DateTime? until,
  Map<String, Object?> f = const {},
}) => TrackerRecord(
  id: id,
  kind: kind,
  parentId: parent,
  title: title,
  occurredAt: at,
  endedAt: until,
  createdAt: _t,
  modifiedAt: _t,
).withFields(f);

SchoolData _data({
  List<TrackerRecord> classes = const [],
  List<TrackerRecord> assignments = const [],
  List<TrackerRecord> items = const [],
  List<TrackerRecord> activities = const [],
  List<TrackerRecord> logs = const [],
  SchoolProfile? profile,
  String? defaultProfile,
}) => buildSchoolData(
  byKind: {
    TrackerKind.schoolClass: classes,
    TrackerKind.schoolAssignment: assignments,
    TrackerKind.schoolItem: items,
    TrackerKind.schoolActivity: activities,
    TrackerKind.schoolLog: logs,
  },
  profile: profile,
  defaultProfile: defaultProfile,
);

void main() {
  test('profiles scope top-level records; children follow parents', () {
    final p1 = SchoolProfile(_r('p1', TrackerKind.schoolProfile));
    final p2 = SchoolProfile(_r('p2', TrackerKind.schoolProfile));
    final classes = [
      _r('c-old', TrackerKind.schoolClass), // pre-profile data → default
      _r('c-2', TrackerKind.schoolClass, f: {'profile': 'p2'}),
    ];
    final assignments = [
      _r('a1', TrackerKind.schoolAssignment, parent: 'c-old'),
      _r('a2', TrackerKind.schoolAssignment, parent: 'c-2'),
      _r('a3', TrackerKind.schoolAssignment, f: {'profile': 'p2'}),
    ];
    final d1 = _data(
      classes: classes,
      assignments: assignments,
      profile: p1,
      defaultProfile: 'p1',
    );
    expect(d1.classes.map((c) => c.id), ['c-old']);
    expect(d1.assignments.map((a) => a.id), ['a1']);
    final d2 = _data(
      classes: classes,
      assignments: assignments,
      profile: p2,
      defaultProfile: 'p1',
    );
    expect(d2.classes.map((c) => c.id), ['c-2']);
    expect(d2.assignments.map((a) => a.id).toSet(), {'a2', 'a3'});
  });

  test('A/B days alternate over school days and skip holidays', () {
    final profile = SchoolProfile(
      _r(
        'p',
        TrackerKind.schoolProfile,
        f: {'scheduleType': 'ab', 'abAnchor': _t.toIso8601String()},
      ),
    );
    final holiday = _r(
      'h',
      TrackerKind.schoolItem,
      at: DateTime(2026, 3, 4),
      f: {'type': 'holiday'},
    );
    final d = _data(profile: profile, items: [holiday], defaultProfile: 'p');
    expect(abLetter(d, _t), 'A'); // Mon
    expect(abLetter(d, DateTime(2026, 3, 3)), 'B'); // Tue
    expect(abLetter(d, DateTime(2026, 3, 4)), isNull); // holiday
    expect(abLetter(d, DateTime(2026, 3, 5)), 'A'); // Thu
    expect(abLetter(d, DateTime(2026, 3, 7)), isNull); // Saturday
    expect(abLetter(d, DateTime(2026, 3, 9)), 'A'); // next Mon (Fri was B)
    expect(abLetter(d, DateTime(2026, 2, 27)), 'B'); // Friday before

    final meeting = [
      const ClassMeeting(weekday: 1, startMinute: 540, endMinute: 600).toJson(),
      const ClassMeeting(weekday: 2, startMinute: 540, endMinute: 600).toJson(),
    ];
    final bOnly = _r(
      'c',
      TrackerKind.schoolClass,
      title: 'Chemistry',
      f: {SchoolField.schedule: meeting, 'abDay': 'B'},
    );
    final d2 = _data(profile: profile, classes: [bOnly], defaultProfile: 'p');
    expect(classesOn(d2, _t), isEmpty);
    expect(classesOn(d2, DateTime(2026, 3, 3)), hasLength(1));
  });

  test('agenda merges classes, sessions, deadlines and lunch in order', () {
    final cls = _r(
      'c',
      TrackerKind.schoolClass,
      title: 'Algebra',
      f: {
        SchoolField.schedule: [
          const ClassMeeting(
            weekday: 1,
            startMinute: 9 * 60,
            endMinute: 10 * 60,
          ).toJson(),
        ],
      },
    );
    final act = _r(
      'act',
      TrackerKind.schoolActivity,
      title: 'Band',
      f: {
        'template': 'marchingBand',
        SchoolField.schedule: [
          const ClassMeeting(
            weekday: 1,
            startMinute: 16 * 60,
            endMinute: 18 * 60,
          ).toJson(),
        ],
      },
    );
    final hw = _r(
      'a',
      TrackerKind.schoolAssignment,
      parent: 'c',
      title: 'Worksheet',
      at: DateTime(2026, 3, 2, 23, 59),
    );
    final d = _data(classes: [cls], activities: [act], assignments: [hw]);
    const s = SchoolSettings(
      modules: {'academics', 'marchingBand'},
      lunchStart: 12 * 60,
      lunchEnd: 12 * 60 + 30,
    );
    final a = agendaFor(d, s, _t);
    expect(a.map((e) => e.kind), [
      AgendaKind.classMeeting,
      AgendaKind.lunch,
      AgendaKind.activity,
      AgendaKind.assignment,
    ]);
    // Turning a module off hides its activities without deleting them.
    final off = agendaFor(d, const SchoolSettings(), _t);
    expect(off.any((e) => e.kind == AgendaKind.activity), isFalse);
  });

  test('weighted categories, custom scale and GPA with level bonus', () {
    final cls = _r(
      'c',
      TrackerKind.schoolClass,
      f: {
        'categories': [
          const GradeCategory('Tests', 60).toJson(),
          const GradeCategory('Homework', 40).toJson(),
        ],
        'level': 'ap',
        SchoolField.credits: 1,
      },
    );
    TrackerRecord a(String id, String cat, double? e, double p) => _r(
      id,
      TrackerKind.schoolAssignment,
      parent: 'c',
      f: {
        'category': cat,
        SchoolField.earned: e,
        SchoolField.possible: p,
      },
    );
    final list = [
      a('t1', 'Tests', 80, 100),
      a('h1', 'Homework', 10, 10),
      a('t2', 'Tests', null, 100),
    ];
    expect(classGrade(cls, list), closeTo(88, 0.001));
    expect(
      classGrade(cls, list, whatIf: {'t2': 1.0}),
      closeTo(94, 0.001),
    );
    const s = SchoolSettings();
    expect(s.letter(88), 'B+');
    final d = _data(classes: [cls], assignments: list);
    final (u, w) = gpaPair(d, s);
    expect(u, closeTo(3.3, 0.001));
    expect(w, closeTo(4.3, 0.001));
  });

  test('custom statuses can count as done', () {
    final s = SchoolSettings(
      customStatuses: [
        StatusDef('turnedIn', 'Turned in', 'Turned in', 0xFF000000, done: true),
      ],
    );
    final a = _r(
      'a',
      TrackerKind.schoolAssignment,
      f: {SchoolField.status: 'turnedIn'},
    );
    expect(assignmentDone(s, a), isTrue);
    expect(assignmentDone(const SchoolSettings(), a), isFalse);
    expect(
      assignmentDone(
        s,
        a.withFields({SchoolField.status: 'graded'}),
      ),
      isTrue,
    );
  });

  test('recurring assignments repeat until their end date', () {
    final a = _r(
      'a',
      TrackerKind.schoolAssignment,
      at: DateTime(2026, 3, 2, 8),
      f: {'repeat': 'weekly', 'repeatUntil': '2026-03-10'},
    );
    expect(nextOccurrence(a), DateTime(2026, 3, 9, 8));
    expect(
      nextOccurrence(a.copyWith(occurredAt: DateTime(2026, 3, 9, 8))),
      isNull,
    );
  });

  test('spaced repetition grows intervals and resets on a miss', () {
    var card = _r('k', TrackerKind.schoolCard);
    final now = DateTime(2026, 3, 2, 10);
    card = card.withFields(reviewCard(card, 5, now));
    expect(card.integer('interval'), 1);
    card = card.withFields(reviewCard(card, 4, now));
    expect(card.integer('interval'), 6);
    card = card.withFields(reviewCard(card, 4, now));
    expect(card.integer('interval'), greaterThan(6));
    expect(cardDue(card, now), isFalse);
    card = card.withFields(reviewCard(card, 1, now));
    expect(card.integer('interval'), 1);
    expect(card.number('ease'), greaterThanOrEqualTo(1.3));
  });

  test('pomodoro phases', () {
    final s = DateTime(2026, 3, 2, 9);
    var p = pomodoroPhase(s, s.add(const Duration(minutes: 10)));
    expect(p.isBreak, isFalse);
    expect(p.remaining, const Duration(minutes: 15));
    p = pomodoroPhase(s, s.add(const Duration(minutes: 27)));
    expect(p.isBreak, isTrue);
    expect(p.cycle, 1);
    // Fourth break is the long one.
    p = pomodoroPhase(s, s.add(const Duration(minutes: 30 * 3 + 25 + 1)));
    expect(p.isBreak && p.isLong, isTrue);
  });

  test('attendance, season record and service hours', () {
    final att = [
      for (final st in ['present', 'present', 'tardy', 'absent', 'excused'])
        _r(st + st.length.toString(), TrackerKind.schoolAttendance, f: {'status': st}),
    ];
    final s = attendanceStats(att);
    expect(s.total, 5);
    expect(s.rate, closeTo(0.75, 0.001));
    final games = [
      _r('g1', TrackerKind.schoolLog, f: {'result': 'win', 'hours': 2}),
      _r('g2', TrackerKind.schoolLog, f: {'result': 'loss', 'hours': 1.5}),
      _r('g3', TrackerKind.schoolLog, f: {'result': 'win'}),
    ];
    expect(seasonRecord(games), (2, 1, 0));
    expect(serviceHours(games), 3.5);
  });

  test('finished classes are not counted twice with their archived grade', () {
    final d = _data(
      classes: [
        _r('c1', TrackerKind.schoolClass, f: {SchoolField.credits: 1.0, 'finished': true}),
        _r('c2', TrackerKind.schoolClass, f: {SchoolField.credits: 0.5}),
      ],
    );
    final grades = [
      _r('g1', TrackerKind.schoolGrade, f: {'classId': 'c1', 'percent': 91.0, SchoolField.credits: 1.0}),
      _r('g2', TrackerKind.schoolGrade, f: {'classId': 'old', 'percent': 80.0, SchoolField.credits: 2.0}),
      _r('g3', TrackerKind.schoolGrade, f: {'classId': 'old2', 'percent': 40.0, SchoolField.credits: 1.0}),
    ];
    expect(creditTotals(d, allGrades: grades), (3.0, 0.5));
  });

  test('reminders: per-assignment offsets, evening before, classes', () {
    final now = DateTime(2026, 3, 2, 8); // Monday 08:00
    final cls = _r('c1', TrackerKind.schoolClass, title: 'Biology', f: {
      SchoolField.schedule: [const ClassMeeting(weekday: 1, startMinute: 600, endMinute: 660).toJson()],
    });
    final due = DateTime(2026, 3, 4, 9); // Wednesday 09:00
    final d = _data(
      classes: [cls],
      assignments: [
        _r('a1', TrackerKind.schoolAssignment, parent: 'c1', title: 'Lab report', at: due, f: {'remind': [60, 1440]}),
        _r('a2', TrackerKind.schoolAssignment, parent: 'c1', title: 'Done already', at: due, f: {SchoolField.status: 'done'}),
      ],
    );
    const s = SchoolSettings(remindClassesMin: 10, remindActivitiesMin: null);
    final plan = planSchoolReminders(d, s, now);
    final times = [for (final p in plan) p.$1];
    expect(times, contains(DateTime(2026, 3, 4, 8))); // 1 h before
    expect(times, contains(DateTime(2026, 3, 3, 9))); // 1 day before
    expect(times, contains(DateTime(2026, 3, 3, 18))); // evening before
    expect(times, contains(DateTime(2026, 3, 2, 9, 50))); // class heads-up
    expect(plan.where((p) => p.$2.contains('Done already')), isEmpty);
    expect(times, orderedEquals([...times]..sort()));
  });

  test('fronting during class time is summed per member', () {
    final now = DateTime(2026, 3, 2, 12); // Monday noon
    final cls = _r('c1', TrackerKind.schoolClass, f: {
      SchoolField.schedule: [const ClassMeeting(weekday: 1, startMinute: 600, endMinute: 660).toJson()],
    });
    final sessions = [
      FrontingSession(id: 's1', memberId: 'm1', startTime: DateTime(2026, 3, 2, 9, 30), endTime: DateTime(2026, 3, 2, 10, 30)),
      FrontingSession(id: 's2', memberId: 'm2', startTime: DateTime(2026, 3, 2, 10, 30), endTime: DateTime(2026, 3, 2, 13)),
    ];
    final m = frontingDuringClass(cls, sessions, now: now, weeks: 1);
    expect(m, {'m1': 30, 'm2': 30});
  });

  test('GPA from archived grades applies level bonuses', () {
    const s = SchoolSettings();
    final grades = [
      _r('g1', TrackerKind.schoolGrade, f: {'percent': 95.0, SchoolField.credits: 1.0, 'level': 'ap'}),
      _r('g2', TrackerKind.schoolGrade, f: {'percent': 85.0, SchoolField.credits: 1.0}),
    ];
    final (u, w) = gpaFromGrades(s, grades);
    expect(u, closeTo(3.5, 1e-9));
    expect(w, closeTo(4.0, 1e-9));
  });
}
