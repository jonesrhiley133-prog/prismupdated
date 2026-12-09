import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_goals.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/shared/notify.dart';

/// Everything the reminder planner reads, gathered so it can be tested
/// without providers.
class WorkReminderInputs {
  const WorkReminderInputs({
    required this.settings,
    required this.schedule,
    required this.metas,
    required this.active,
    required this.sessions,
    required this.jobs,
    required this.paychecks,
    required this.timeOff,
  });
  final WorkSettings settings;
  final List<ScheduledShift> schedule;
  final Map<String, ShiftMeta> metas;
  final List<WorkSession> active;
  final List<WorkSession> sessions;
  final List<JobProfile> jobs;
  final List<Paycheck> paychecks;
  final List<TimeOff> timeOff;
}

DateTime _at9(DateTime d) => DateTime(d.year, d.month, d.day, 9);

/// The Work reminders to hold, soonest first. Only future times. Wording is
/// plain and never pushes anyone to work more.
List<PrismOneShot> planWorkReminders(WorkReminderInputs i, DateTime now, {bool use24h = false}) {
  final s = i.settings;
  final out = <PrismOneShot>[];
  final fmt = use24h ? DateFormat.Hm() : DateFormat.jm();
  final names = {for (final j in i.jobs) j.id: j.name};
  String jobName(String id) => names[id] ?? 'work';

  // Scheduled shifts in the next two weeks.
  final rules = {for (final r in i.schedule) r.id: r};
  final done = {for (final m in i.metas.values) ?m.scheduleKey};
  final planned = expandSchedule(i.schedule.map((r) => r.rule), dayOf(now), addDays(dayOf(now), 15));
  for (final p in planned) {
    if (!countsAsPlanned(p.status) || done.contains(p.id)) continue;
    final rule = rules[p.id.split('@').first];
    final before = rule?.reminderMin ?? s.remindBeforeMin;
    if (before != null && before > 0) {
      final at = p.start.subtract(Duration(minutes: before));
      if (at.isAfter(now)) {
        out.add(
          PrismOneShot(
            at: at,
            title: 'Shift coming up',
            body: '${jobName(p.jobId)} at ${fmt.format(p.start)}.',
          ),
        );
      }
    }
    if (s.remindForgotIn) {
      final at = p.start.add(const Duration(minutes: 15));
      // Already clocked in for this one (or close to it): nothing to remind.
      final clockedIn = i.sessions.any(
        (w) =>
            w.jobId == p.jobId &&
            !w.startedAt.isBefore(p.start.subtract(const Duration(hours: 2))) &&
            w.startedAt.isBefore(p.end),
      );
      if (at.isAfter(now) && !clockedIn) {
        out.add(
          PrismOneShot(
            at: at,
            title: 'Clock in?',
            body:
                'Your ${jobName(p.jobId)} shift started at ${fmt.format(p.start)}. Tap if you want to log it.',
          ),
        );
      }
    }
  }

  // Shifts that are running now.
  for (final w in i.active) {
    if (s.remindForgotOut && s.forgotOutHours > 0) {
      final at = w.startedAt.add(Duration(hours: s.forgotOutHours));
      if (at.isAfter(now)) {
        out.add(
          PrismOneShot(
            at: at,
            title: 'Still clocked in',
            body:
                'Your ${jobName(w.jobId)} shift has been running ${s.forgotOutHours} hours. Clock out if you’re done.',
          ),
        );
      }
    }
    final brk = s.breakReminderMin;
    if (brk != null && brk > 0) {
      final hadBreak = (i.metas[w.id]?.breaks.isNotEmpty ?? false) || w.breakSeconds > 0;
      final at = w.startedAt.add(Duration(minutes: brk));
      if (!hadBreak && at.isAfter(now)) {
        out.add(PrismOneShot(at: at, title: 'Break time?', body: 'A reminder to take a break if you can.'));
      }
    }
  }

  // Paydays: this period and the next, unless already recorded.
  if (s.remindPayday) {
    for (final j in i.jobs) {
      if (j.job.isArchived) continue;
      var pp = payPeriodFor(j.paySchedule, now);
      for (var n = 0; n < 2; n++) {
        final recorded = i.paychecks.any(
          (c) => c.jobId == j.id && dayKey(c.periodStart) == dayKey(pp.start) && c.actual != null,
        );
        final at = _at9(pp.payday);
        if (!recorded && at.isAfter(now)) {
          out.add(
            PrismOneShot(
              at: at,
              title: 'Payday',
              body:
                  'Your ${j.name} pay for ${DateFormat.MMMd().format(pp.start)} – ${DateFormat.MMMd().format(pp.lastDay)} may arrive today.',
            ),
          );
        }
        pp = payPeriodFor(j.paySchedule, pp.end);
      }
    }
  }

  // Approved time off: the day before it starts.
  if (s.remindTimeOff) {
    for (final t in i.timeOff) {
      if (t.status != 'approved') continue;
      final at = _at9(addDays(t.start, -1));
      if (at.isAfter(now)) {
        out.add(
          PrismOneShot(
            at: at,
            title: 'Time off tomorrow',
            body: t.days == 1 ? 'Your day off starts tomorrow.' : 'Your ${t.days} days off start tomorrow.',
          ),
        );
      }
    }
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// Keeps Work notifications in step with the records.
class WorkNotificationScheduler {
  WorkNotificationScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;
  bool _again = false;

  static const _ongoingId = PrismNotify.workBase + 900;
  static const _alertSlot = PrismNotify.workBase + 800;
  static const _deliveredKey = 'work.notify.goals';

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(workSessionsProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen(scheduledShiftsProvider, (_, _) => kick());
    ref.listen(shiftMetaProvider, (_, _) => kick());
    ref.listen(workSettingsProvider, (_, _) => kick());
    ref.listen(paychecksProvider, (_, _) => kick());
    ref.listen(timeOffProvider, (_, _) => kick());
    ref.listen(workGoalsProvider, (_, _) => kick());
    _tick = Timer.periodic(const Duration(hours: 1), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (kIsWeb) return;
    if (_busy) {
      // Re-run once the current pass finishes so this change isn't lost.
      _again = true;
      return;
    }
    _busy = true;
    try {
      final on = isFeatureOn(ref, 'work');
      final s = ref.read(workSettingsProvider);
      final now = DateTime.now();
      final active = ref.read(activeWorkSessionsProvider);
      final plan = on
          ? planWorkReminders(
              WorkReminderInputs(
                settings: s,
                schedule: ref.read(scheduledShiftsProvider),
                metas: ref.read(shiftMetaProvider),
                active: active,
                sessions: ref.read(workSessionsProvider).value ?? const [],
                jobs: ref.read(jobProfilesProvider),
                paychecks: ref.read(paychecksProvider),
                timeOff: ref.read(timeOffProvider),
              ),
              now,
              use24h: s.time24,
            )
          : const <PrismOneShot>[];
      final svc = ref.read(localNotificationServiceProvider);
      await PrismNotify.syncOneShots(
        svc,
        base: PrismNotify.workBase,
        count: 500,
        plan: plan,
        details: PrismNotify.details('prism_work', 'Work'),
      );
      await _ongoing(svc, on && s.ongoingNotification ? active : const []);
      if (on && s.remindGoals) await _goals(svc, now);
    } catch (e) {
      debugPrint('[Work] notifications failed: $e');
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        _debounce?.cancel();
        _debounce = Timer(const Duration(seconds: 3), _run);
      }
    }
  }

  Future<void> _ongoing(LocalNotificationService svc, List<WorkSession> active) async {
    if (active.isEmpty) {
      await svc.cancel(_ongoingId);
      return;
    }
    final w = active.first;
    final names = ref.read(jobProfileByIdProvider);
    final s = ref.read(workSettingsProvider);
    final fmt = s.time24 ? DateFormat.Hm() : DateFormat.jm();
    await svc.showImmediate(
      id: _ongoingId,
      title: 'On shift · ${names[w.jobId]?.name ?? 'Work'}',
      body: 'Since ${fmt.format(w.startedAt)}',
      details: NotificationDetails(
        android: AndroidNotificationDetails(
          'prism_work_ongoing',
          'Work (on shift)',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          usesChronometer: true,
          when: w.startedAt.millisecondsSinceEpoch,
          showWhen: true,
        ),
      ),
    );
  }

  /// Shows each reached goal once. Savings goals only count what was added.
  Future<void> _goals(LocalNotificationService svc, DateTime now) async {
    final inputs = ref.read(workInputsProvider);
    final paychecks = ref.read(paychecksProvider);
    final prefs = await SharedPreferences.getInstance();
    final delivered = (prefs.getStringList(_deliveredKey) ?? const <String>[]).toList();
    final fresh = <(String, String)>[];
    for (final g in ref.read(workGoalsProvider)) {
      if (g.status != 'active' || g.target <= 0) continue;
      final (v, target, from, _) = goalProgress(g, inputs, paychecks, now);
      if (v < target) continue;
      final key = '${g.id}|${dayKey(from)}';
      if (delivered.contains(key)) continue;
      fresh.add((key, g.name));
    }
    for (final (i, (key, name)) in fresh.take(3).indexed) {
      await svc.showImmediate(
        id: _alertSlot + (delivered.length + i) % 50,
        title: 'Goal reached',
        body: name.trim().isEmpty ? 'You reached a goal.' : 'You reached “${name.trim()}”.',
        details: PrismNotify.details('prism_work', 'Work'),
      );
      delivered.add(key);
    }
    if (fresh.isNotEmpty) {
      await prefs.setStringList(
        _deliveredKey,
        delivered.length > 200 ? delivered.sublist(delivered.length - 200) : delivered,
      );
    }
  }
}

final workNotificationSchedulerProvider = Provider<WorkNotificationScheduler>((ref) {
  final s = WorkNotificationScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts Work notifications a little after launch.
final workBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 45), () {
    if (!ref.mounted || !isFeatureOn(ref, 'work')) return;
    ref.read(workNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
