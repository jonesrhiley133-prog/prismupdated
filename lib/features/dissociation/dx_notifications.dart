import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/shared/notify.dart';

int? _minutes(String? hhmm) {
  if (hhmm == null) return null;
  final p = hhmm.split(':');
  if (p.length != 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null) return null;
  return h * 60 + m;
}

/// True when [t] falls inside quiet hours (which may wrap past midnight).
bool dxInQuiet(DateTime t, String? from, String? to) {
  final f = _minutes(from), e = _minutes(to ?? '07:00');
  if (f == null || e == null || f == e) return false;
  final m = t.hour * 60 + t.minute;
  return f < e ? (m >= f && m < e) : (m >= f || m < e);
}

/// Dissociation reminders for the next [days] days. Everything is off unless
/// the user turned it on. Wording never predicts, judges or names the topic
/// when discreet wording is on (the default).
List<PrismOneShot> planDxReminders(DxSettings s, DateTime now, {int drafts = 0, int days = 14}) {
  if (s.lowStim && s.lowStimMuteNotifications) return const [];
  final out = <PrismOneShot>[];
  final discreet = s.discreetNotifications;
  final customTitle = s.notificationTitle;
  final checkTitle = customTitle ?? (discreet ? 'A gentle check-in' : 'Dissociation check-in');
  final checkBody =
      s.notificationBody ??
      (discreet ? 'Open Prism if you’d like a moment.' : 'Log how things are, if you want to. No pressure.');
  final allowedDays = s.checkInDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : s.checkInDays;
  final today = DateTime(now.year, now.month, now.day);

  void add(DateTime at, String title, String body, String payload) {
    if (!at.isAfter(now) || dxInQuiet(at, s.quietFrom, s.quietTo)) return;
    out.add(PrismOneShot(at: at, title: title, body: body, payload: payload));
  }

  for (var d = 0; d < days; d++) {
    final day = DateTime(today.year, today.month, today.day + d);
    if (s.remindCheckIn && allowedDays.contains(day.weekday)) {
      for (final t in s.checkInTimes) {
        final m = _minutes(t);
        if (m != null) add(day.add(Duration(minutes: m)), checkTitle, checkBody, 'dx:checkin');
      }
    }
    if (s.remindGrounding) {
      final m = _minutes(s.groundingTime ?? '12:00') ?? 720;
      add(
        day.add(Duration(minutes: m)),
        customTitle ?? (discreet ? 'A small pause' : 'Grounding reminder'),
        discreet ? 'A minute for yourself, if it helps.' : 'A grounding activity is there if you want one.',
        'dx:grounding',
      );
    }
    if (s.remindDrafts && drafts > 0 && d < 3) {
      add(
        day.add(const Duration(hours: 19)),
        customTitle ?? (discreet ? 'Something saved for later' : 'Drafts waiting'),
        discreet
            ? 'You have notes saved for later, whenever you’re ready.'
            : 'You have unfinished entries, whenever you’re ready.',
        'dx:drafts',
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(PrismNotify.maxOneShots).toList();
}

class DxNotificationScheduler {
  DxNotificationScheduler(this.ref);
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

    ref.listen(dxSettingsProvider, (_, _) => kick(), fireImmediately: true);
    ref.listen(dxDraftsProvider, (a, b) {
      if ((a?.length ?? 0) != b.length) kick();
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
      // Re-run once the current pass finishes so this change isn't lost.
      _again = true;
      return;
    }
    _busy = true;
    try {
      final on = isFeatureOn(ref, 'dissociation');
      final plan = on
          ? planDxReminders(
              ref.read(dxSettingsProvider),
              DateTime.now(),
              drafts: ref.read(dxDraftsProvider).length,
            )
          : const <PrismOneShot>[];
      await PrismNotify.syncOneShots(
        ref.read(localNotificationServiceProvider),
        base: PrismNotify.dxBase,
        count: 200,
        plan: plan,
        details: PrismNotify.details('prism_checkins', 'Check-ins'),
      );
    } catch (e) {
      debugPrint('[Dx] notifications failed: $e');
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

final dxNotificationSchedulerProvider = Provider<DxNotificationScheduler>((ref) {
  final s = DxNotificationScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts reminders a little after launch, only if the feature is on.
final dxBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 50), () {
    if (!ref.mounted || !isFeatureOn(ref, 'dissociation')) return;
    ref.read(dxNotificationSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});
