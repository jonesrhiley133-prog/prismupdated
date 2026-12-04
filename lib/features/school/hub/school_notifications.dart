import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/shared/notify.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// One planned School Life notification.
typedef SchoolReminder = (DateTime at, String title, String body);

/// Plans the next week of School Life reminders: assignment reminders set
/// on each assignment, the evening-before nudge, and optional heads-ups
/// before classes and activities. Pure, so it can be tested.
List<SchoolReminder> planSchoolReminders(
  SchoolData d,
  SchoolSettings s,
  DateTime now,
) {
  final out = <SchoolReminder>[];
  final horizon = now.add(const Duration(days: 7));
  bool inWindow(DateTime t) => t.isAfter(now) && t.isBefore(horizon);

  if (s.remindAssignments) {
    for (final a in d.assignments) {
      final due = a.occurredAt;
      if (due == null || assignmentDone(s, a)) continue;
      final parent = d.parentOf(a)?.title;
      for (final m in a.fields['remind'] is List ? (a.fields['remind'] as List).whereType<int>() : const <int>[]) {
        final at = due.subtract(Duration(minutes: m));
        if (inWindow(at)) {
          out.add((at, a.title, [?parent, 'Due ${_rel(m)}'].join(' · ')));
        }
      }
      final eve = dayOnly(due).subtract(const Duration(days: 1)).add(Duration(hours: s.remindHour));
      if (inWindow(eve) && eve.isBefore(due)) {
        out.add((eve, 'Due tomorrow: ${a.title}', parent ?? 'School Life'));
      }
    }
  }

  for (var i = 0; i < 7; i++) {
    final day = dayOnly(now).add(Duration(days: i));
    if (s.remindClassesMin != null && s.moduleOn('academics')) {
      for (final (c, m) in classesOn(d, day)) {
        final at = day.add(Duration(minutes: m.startMinute - s.remindClassesMin!));
        if (inWindow(at)) {
          final room = c.str(SchoolField.room);
          out.add((at, c.title, 'Starts in ${s.remindClassesMin} min${room == null ? '' : ' · $room'}'));
        }
      }
    }
    if (s.remindActivitiesMin != null && !isHoliday(d, day)) {
      for (final a in d.activities) {
        if (a.flag('archived') || !s.moduleOn(templateFor(a.str('template')).module)) continue;
        for (final m in activitySchedule(a)) {
          if (m.weekday != day.weekday) continue;
          final at = day.add(Duration(minutes: m.startMinute - s.remindActivitiesMin!));
          if (inWindow(at)) out.add((at, a.title, 'Starts in ${s.remindActivitiesMin} min'));
        }
      }
    }
  }
  // School events logged ahead of time, the morning of.
  for (final l in d.logs) {
    final t = l.occurredAt;
    if (t == null || !t.isAfter(now)) continue;
    final at = l.parentId == null ? dayOnly(t).add(const Duration(hours: 7)) : null;
    if (at != null && inWindow(at) && at.isBefore(t)) out.add((at, l.title, 'Today at ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'));
  }
  out.sort((a, b) => a.$1.compareTo(b.$1));
  return out;
}

String _rel(int m) => m >= 1440
    ? 'in ${m ~/ 1440} day${m >= 2880 ? 's' : ''}'
    : m >= 60
    ? 'in ${m ~/ 60} h'
    : 'in $m min';

class SchoolReminderScheduler {
  SchoolReminderScheduler(this.ref);
  final Ref ref;
  String _sig = '';
  Timer? _debounce;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), _reschedule);
    }

    ref.listen<SchoolData>(schoolDataProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen<SchoolSettings>(schoolSettingsProvider, (_, _) => kick());
  }

  void dispose() => _debounce?.cancel();

  Future<void> _reschedule() async {
    if (kIsWeb) return;
    final plan = isFeatureOn(ref, 'school')
        ? planSchoolReminders(ref.read(schoolDataProvider), ref.read(schoolSettingsProvider), DateTime.now())
        : const <SchoolReminder>[];
    final sig = plan.map((p) => '${p.$1.millisecondsSinceEpoch}${p.$2}${p.$3}').join('|');
    if (sig == _sig) return;
    _sig = sig;
    try {
      final svc = ref.read(localNotificationServiceProvider);
      await svc.cancelRange(PrismNotify.schoolBase, PrismNotify.range);
      for (final (i, p) in plan.take(PrismNotify.range).indexed) {
        await svc.scheduleOneShot(
          id: PrismNotify.schoolBase + i,
          title: p.$2,
          body: p.$3,
          scheduledFor: p.$1,
          details: PrismNotify.details('prism_school', 'School Life'),
          payload: 'prism:school',
        );
      }
    } catch (e) {
      debugPrint('[School] reminder scheduling failed: $e');
    }
  }
}

final schoolReminderSchedulerProvider = Provider<SchoolReminderScheduler>((ref) {
  final s = SchoolReminderScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts School Life reminders a few seconds after launch.
final schoolBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 8), () {
    if (!ref.mounted) return;
    ref.read(schoolReminderSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
