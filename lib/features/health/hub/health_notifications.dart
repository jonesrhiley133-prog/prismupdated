import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/shared/notify.dart';

/// One scheduled Health reminder.
class HealthReminderPlan {
  const HealthReminderPlan({
    required this.at,
    required this.title,
    required this.body,
    required this.kind,
  });
  final DateTime at;
  final String title;
  final String body;

  /// dose, followup, appt or refill.
  final String kind;
}

/// Reminders for the next [days] days: scheduled doses not yet recorded
/// (plus one gentle follow-up after the snooze time), appointment
/// reminders, and refills coming up. With private notifications on, no
/// medication, provider or visit names appear. The wording only reminds;
/// it never tells anyone how much to take.
List<HealthReminderPlan> planHealthReminders({
  required List<Medication> meds,
  required List<MedEvent> events,
  required List<Appointment> appts,
  required HealthSettings settings,
  required DateTime now,
  int days = 2,
  int max = 500,
}) {
  final private = settings.privateNotifications;
  final hm = DateFormat.jm();
  final out = <HealthReminderPlan>[];
  if (settings.medReminders) {
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < days; i++) {
      for (final s in doseSchedule(
        meds,
        events,
        today.add(Duration(days: i)),
      )) {
        if (s.logged || !s.med.remind) continue;
        final title = private ? 'Health reminder' : s.med.name;
        final body = private
            ? 'A scheduled dose is due.'
            : 'Scheduled for ${hm.format(s.scheduled)}. Tap to record it.';
        if (s.scheduled.isAfter(now))
          out.add(
            HealthReminderPlan(
              at: s.scheduled,
              title: title,
              body: body,
              kind: 'dose',
            ),
          );
        final follow = s.scheduled.add(
          Duration(minutes: settings.snoozeMinutes),
        );
        if (follow.isAfter(now)) {
          out.add(
            HealthReminderPlan(
              at: follow,
              title: title,
              body: private
                  ? 'A dose hasn’t been recorded yet.'
                  : 'The ${hm.format(s.scheduled)} dose isn’t recorded yet.',
              kind: 'followup',
            ),
          );
        }
      }
    }
  }
  if (settings.apptReminders) {
    for (final a in appts) {
      if (!a.isUpcoming) continue;
      for (final m in a.remindMinutes) {
        final at = a.start.subtract(Duration(minutes: m));
        if (!at.isAfter(now)) continue;
        final when = m >= 1440
            ? (m ~/ 1440 == 1 ? 'tomorrow' : 'in ${m ~/ 1440} days')
            : (m >= 60 ? 'in ${m ~/ 60} h' : 'in $m min');
        out.add(
          HealthReminderPlan(
            at: at,
            title: private ? 'Health reminder' : a.title,
            body: private
                ? 'An appointment is coming up $when.'
                : 'Appointment $when, at ${hm.format(a.start)}.',
            kind: 'appt',
          ),
        );
      }
    }
  }
  if (settings.refillReminders) {
    var at = DateTime(now.year, now.month, now.day, 10);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    final soon = [
      for (final m in meds)
        if (!m.archived && m.refillSoon(now)) m,
    ];
    if (soon.isNotEmpty) {
      out.add(
        HealthReminderPlan(
          at: at,
          title: private ? 'Health reminder' : 'Refill coming up',
          body: private
              ? 'A refill may be needed soon.'
              : '${soon.map((m) => m.name).join(', ')} may need a refill soon.',
          kind: 'refill',
        ),
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(max).toList();
}

class HealthNotificationScheduler {
  HealthNotificationScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;
  String? _sig;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(medicationsProvider, (_, _) => kick());
    ref.listen(medEventsProvider, (_, _) => kick());
    ref.listen(appointmentsProvider, (_, _) => kick());
    ref.listen(healthSettingsProvider, (_, _) => kick(), fireImmediately: true);
    _tick = Timer.periodic(const Duration(hours: 1), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (_busy || kIsWeb) return;
    _busy = true;
    try {
      final plan = isFeatureOn(ref, 'health')
          ? planHealthReminders(
              meds: ref.read(medicationsProvider),
              events: ref.read(medEventsProvider),
              appts: ref.read(appointmentsProvider),
              settings: ref.read(healthSettingsProvider),
              now: DateTime.now(),
            )
          : const <HealthReminderPlan>[];
      final sig = plan
          .map((p) => '${p.at.millisecondsSinceEpoch}${p.title}${p.body}')
          .join('|');
      if (sig == _sig) return;
      _sig = sig;
      final svc = ref.read(localNotificationServiceProvider);
      await svc.cancelRange(PrismNotify.healthBase, PrismNotify.range);
      final details = PrismNotify.details('prism_health', 'Health');
      for (final (i, p) in plan.indexed) {
        await svc.scheduleOneShot(
          id: PrismNotify.healthBase + i,
          title: p.title,
          body: p.body,
          scheduledFor: p.at,
          details: details,
          payload: 'prism:health',
        );
      }
    } catch (e) {
      debugPrint('[Health] reminders failed: $e');
    } finally {
      _busy = false;
    }
  }
}

final healthNotificationSchedulerProvider =
    Provider<HealthNotificationScheduler>((ref) {
      final s = HealthNotificationScheduler(ref)..start();
      ref.onDispose(s.dispose);
      return s;
    });

/// Starts Health reminders a little after launch.
final healthBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 16), () {
    if (!ref.mounted || !isFeatureOn(ref, 'health')) return;
    ref.read(healthNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
