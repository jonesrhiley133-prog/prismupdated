import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/services/local_notification_service.dart';

/// One planned one-shot notification.
class PrismOneShot {
  const PrismOneShot({required this.at, required this.title, required this.body, this.payload});
  final DateTime at;
  final String title;
  final String body;
  final String? payload;
}

/// Notification channels and id ranges used by the 0.24 modules. Each range
/// holds 1000 ids so a module can cancel all of its own notifications.
abstract final class PrismNotify {
  static const availabilityBase = 1500000000;
  static const hydrationBase = 1500001000;
  static const automationBase = 1500002000;
  static const habitBase = 1500003000;
  static const subsystemBase = 1500004000;
  static const schoolBase = 1500005000;
  static const pollBase = 1500006000;
  static const financeBase = 1500007000;
  static const notesBase = 1500008000;
  static const healthBase = 1500009000;
  static const chatBase = 1500010000;
  static const moodBase = 1500011000;
  static const workBase = 1500012000;
  static const dxBase = 1500013000;
  static const cycleBase = 1500014000;
  static const fitnessBase = 1500015000;
  static const nourishBase = 1500016000;
  static const range = 1000;

  /// How many one-shots a module keeps scheduled at once. Android allows an
  /// app about 500 alarms in total, and every native schedule rewrites the
  /// plugin's stored list, so modules keep only the soonest ones; the rest
  /// are scheduled as these pass (planners re-run hourly and on changes).
  static const maxOneShots = 64;

  static NotificationDetails details(String channelId, String channelName) {
    final android = AndroidNotificationDetails(
      channelId,
      channelName,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const darwin = DarwinNotificationDetails();
    return NotificationDetails(android: android, iOS: darwin, macOS: darwin);
  }

  /// A stable fingerprint of a plan (FNV-1a), the same across launches.
  @visibleForTesting
  static String fingerprint(Iterable<PrismOneShot> plan, {String salt = ''}) {
    var h = 0x811c9dc5;
    void add(String s) {
      for (final c in s.codeUnits) {
        h ^= c;
        h = (h * 0x01000193) & 0xFFFFFFFF;
      }
    }

    add(salt);
    for (final p in plan) {
      add('${p.at.millisecondsSinceEpoch}|${p.title}|${p.body}|${p.payload}\n');
    }
    return h.toRadixString(16);
  }

  /// Makes the platform hold exactly [plan] (soonest [max] future items) in
  /// the ids starting at [base]. When the plan matches what was scheduled
  /// last time and those notifications are still pending, nothing is sent
  /// to the platform at all, so launching the app costs no rescheduling.
  static Future<void> syncOneShots(
    LocalNotificationService svc, {
    required int base,
    required List<PrismOneShot> plan,
    required NotificationDetails details,
    int max = maxOneShots,
    int count = range,
    String salt = '',
    DateTime? now,
  }) async {
    final t = now ?? DateTime.now();
    final items = [
      for (final p in plan)
        if (p.at.isAfter(t)) p,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final keep = items.take(max < count ? max : count).toList();
    final sig = fingerprint(keep, salt: salt);
    final key = 'prism_notify_sig_$base';
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (prefs.getString(key) == sig) {
        final pending = (await svc.pendingNotificationRequests())
            .where((p) => p.id >= base && p.id < base + count)
            .length;
        if (pending == keep.length) return;
      }
    } catch (_) {}
    await svc.cancelRange(base, count);
    for (final (i, p) in keep.indexed) {
      await svc.scheduleOneShot(
        id: base + i,
        title: p.title,
        body: p.body,
        scheduledFor: p.at,
        details: details,
        payload: p.payload,
      );
    }
    try {
      await prefs?.setString(key, sig);
    } catch (_) {}
  }
}
