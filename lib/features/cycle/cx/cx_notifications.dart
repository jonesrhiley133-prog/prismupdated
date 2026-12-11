// Cycle reminders. Nothing is scheduled unless the person adds a reminder.
// With discreet wording (the default) notifications never mention periods,
// cycles or bleeding.
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/shared/notify.dart';

/// Reminder types offered in Settings.
const cxReminderTypes = <String, (String, String)>{
  'upcoming': ('Upcoming period', 'Próximo periodo'),
  'daily': ('Daily log', 'Registro diario'),
  'start': ('Period start check', 'Comprobar inicio'),
  'end': ('Period end check', 'Comprobar final'),
  'medication': ('Medication', 'Medicación'),
  'care': ('Personal care', 'Autocuidado'),
  'custom': ('Custom', 'Personalizado'),
};

/// Plans reminders for the next [days] days.
List<PrismOneShot> planCxReminders({
  required CxSettings settings,
  required List<CxReminder> reminders,
  required CxForecast forecast,
  required DateTime now,
  int days = 21,
}) {
  final out = <PrismOneShot>[];
  final discreet = settings.discreet;
  final period = settings.periodWord('period');
  final today = DateTime(now.year, now.month, now.day);
  final next = settings.predictions ? forecast.next : null;

  void add(DateTime at, String title, String body, String payload) {
    if (!at.isAfter(now)) return;
    out.add(PrismOneShot(at: at, title: title, body: body, payload: payload));
  }

  for (final r in reminders.where((r) => r.enabled)) {
    final at = Duration(minutes: r.minutes.clamp(0, 24 * 60 - 1));
    final custom = r.title.trim().isEmpty ? null : r.title.trim();
    final body = r.body?.trim().isNotEmpty ?? false ? r.body!.trim() : null;
    switch (r.type) {
      case 'upcoming':
        if (next == null) break;
        final day = cxAdd(next.earliest, -r.daysBefore);
        add(
          day.add(at),
          custom ?? (discreet ? 'Prism reminder' : 'Your $period may start soon'),
          body ??
              (discreet
                  ? 'A note you asked for.'
                  : 'Estimated ${_range(next.earliest, next.latest)}. This is an estimate, not a certainty.'),
          'cycle:upcoming',
        );
      case 'start':
        if (next == null) break;
        add(
          next.start.add(at),
          custom ?? (discreet ? 'Prism check-in' : 'Has your $period started?'),
          body ?? (discreet ? 'Open Prism to log, if you want.' : 'Log it in Prism if it has.'),
          'cycle:start',
        );
      case 'end':
        final last = forecast.lastStart;
        if (last == null || forecast.bleedingToday < 2) break;
        final day = cxAdd(last, forecast.periodDays);
        add(
          day.add(at),
          custom ?? (discreet ? 'Prism check-in' : 'Has your $period ended?'),
          body ?? (discreet ? 'Open Prism to log, if you want.' : 'You can mark the last day in Prism.'),
          'cycle:end',
        );
      default:
        final allowed = r.weekdays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : r.weekdays;
        final (title, text) = switch (r.type) {
          'daily' => (discreet ? 'Prism check-in' : 'Cycle log', 'A moment to log, if you’d like.'),
          'medication' => (discreet ? 'Prism reminder' : 'Medication', 'A reminder you set.'),
          'care' => (
            discreet ? 'A small pause' : 'Personal care',
            'Something kind for yourself, if it helps.',
          ),
          _ => ('Prism reminder', 'A reminder you set.'),
        };
        for (var d = 0; d < days; d++) {
          final day = DateTime(today.year, today.month, today.day + d);
          if (allowed.contains(day.weekday)) {
            add(day.add(at), custom ?? title, body ?? text, 'cycle:${r.type}');
          }
        }
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(PrismNotify.maxOneShots).toList();
}

String _range(DateTime a, DateTime b) {
  String f(DateTime d) => '${d.day}/${d.month}';
  return a == b ? f(a) : '${f(a)}–${f(b)}';
}

class CxNotificationScheduler {
  CxNotificationScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;
  bool _again = false;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(cxSettingsProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen(cxRemindersProvider, (_, _) => kick());
    ref.listen(cxForecastProvider, (a, b) {
      if (a?.next?.start != b.next?.start || a?.bleedingToday != b.bleedingToday) kick();
    });
    _tick = Timer.periodic(const Duration(hours: 6), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (kIsWeb) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final on = isFeatureOn(ref, 'cycle');
      final plan = on
          ? planCxReminders(
              settings: ref.read(cxSettingsProvider),
              reminders: ref.read(cxRemindersProvider),
              forecast: ref.read(cxForecastProvider),
              now: DateTime.now(),
            )
          : const <PrismOneShot>[];
      await PrismNotify.syncOneShots(
        ref.read(localNotificationServiceProvider),
        base: PrismNotify.cycleBase,
        count: 200,
        plan: plan,
        details: PrismNotify.details('prism_checkins', 'Check-ins'),
      );
    } catch (e) {
      debugPrint('[Cycle] notifications failed: $e');
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        _debounce?.cancel();
        _debounce = Timer(const Duration(seconds: 3), _run);
      }
    }
  }
}

final cxNotificationSchedulerProvider = Provider<CxNotificationScheduler>((ref) {
  final s = CxNotificationScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts reminders a little after launch, only if the feature is on.
final cxBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 55), () {
    if (!ref.mounted || !isFeatureOn(ref, 'cycle')) return;
    ref.read(cxNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
