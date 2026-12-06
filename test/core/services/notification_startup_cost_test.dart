import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/shared/notify.dart';

/// A fake plugin that keeps a pending list, like the platform does.
class _Plugin implements FlutterLocalNotificationsPlugin {
  final calls = <Invocation>[];
  final pending = <int, PendingNotificationRequest>{};

  int count(String name) => calls.where((c) => c.memberName == Symbol(name)).length;

  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add(i);
    switch (i.memberName) {
      case #initialize:
        return Future<bool?>.value(true);
      case #resolvePlatformSpecificImplementation:
        return null;
      case #pendingNotificationRequests:
        return Future.value(pending.values.toList());
      case #zonedSchedule:
        final id = i.namedArguments[#id] as int;
        pending[id] = PendingNotificationRequest(id, '', '', null);
        return Future<void>.value();
      case #cancel:
        pending.remove(i.namedArguments[#id] as int);
        return Future<void>.value();
    }
    return Future<void>.value();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (_) => throw PlatformException(code: 'unavailable'),
    );
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('cancelRange only cancels ids that are actually pending', () async {
    final plugin = _Plugin();
    final svc = LocalNotificationService(plugin: plugin);
    plugin.pending[1005] = PendingNotificationRequest(1005, '', '', null);
    plugin.pending[9] = PendingNotificationRequest(9, '', '', null);
    await svc.cancelRange(1000, 1000);
    expect(plugin.count('cancel'), 1, reason: 'not one call per id in the range');
    expect(plugin.pending.keys, [9]);
    svc.dispose();
  });

  test('an unchanged plan is not rescheduled on the next launch, and is capped', () async {
    final plugin = _Plugin();
    final svc = LocalNotificationService(plugin: plugin);
    final now = DateTime.now();
    final plan = [
      for (var i = 0; i < 200; i++) PrismOneShot(at: now.add(Duration(hours: i + 1)), title: 'Fictional $i', body: 'Body'),
    ];
    await PrismNotify.syncOneShots(svc, base: 5000, plan: plan, details: const NotificationDetails(), now: now);
    expect(plugin.count('zonedSchedule'), PrismNotify.maxOneShots);
    plugin.calls.clear();
    await PrismNotify.syncOneShots(svc, base: 5000, plan: plan, details: const NotificationDetails(), now: now);
    expect(plugin.count('zonedSchedule'), 0);
    expect(plugin.count('cancel'), 0);
    // If the platform lost them, they're put back.
    plugin.pending.clear();
    await PrismNotify.syncOneShots(svc, base: 5000, plan: plan, details: const NotificationDetails(), now: now);
    expect(plugin.count('zonedSchedule'), PrismNotify.maxOneShots);
    svc.dispose();
  });

  test('tracker fields are parsed once and callers get their own copy', () {
    final r = TrackerRecord(
      id: 'r1',
      kind: 'k',
      data: '{"a":"x","n":2,"on":true}',
      createdAt: DateTime(2026),
      modifiedAt: DateTime(2026),
    );
    expect(r.str('a'), 'x');
    expect(r.integer('n'), 2);
    expect(r.flag('on'), isTrue);
    final f = r.fields..['a'] = 'changed';
    expect(f['a'], 'changed');
    expect(r.str('a'), 'x', reason: 'changing a copy never changes the record');
    expect(r.withFields({'a': 'y'}).str('a'), 'y');
  });
}
