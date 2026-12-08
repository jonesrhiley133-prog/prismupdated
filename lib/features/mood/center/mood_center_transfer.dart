import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/services/local_notification_service.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/shared/notify.dart';

// ── Reminders ────────────────────────────────────────────────────────────────

int? _minutes(String? hhmm) {
  if (hhmm == null) return null;
  final p = hhmm.split(':');
  if (p.length != 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h > 23 || m > 59) return null;
  return h * 60 + m;
}

/// Whether [minute] (0–1439) falls inside quiet hours, which may wrap past
/// midnight.
bool inQuietHours(int minute, String? start, String? end) {
  final s = _minutes(start), e = _minutes(end);
  if (s == null || e == null || s == e) return false;
  return s < e ? minute >= s && minute < e : minute >= s || minute < e;
}

/// Check-in reminders for the next [days] days. Times inside quiet hours
/// are skipped. With private previews on (the default), the notification
/// doesn't say it's about mood; it never includes anything logged.
List<PrismOneShot> planMoodReminders(
  MoodSettings s,
  DateTime now, {
  int days = 7,
}) {
  if (!s.remindersOn) return const [];
  final out = <PrismOneShot>[];
  for (var d = 0; d < days; d++) {
    for (final t in s.reminderTimes) {
      final m = _minutes(t);
      if (m == null || inQuietHours(m, s.quietStart, s.quietEnd)) continue;
      final at = DateTime(now.year, now.month, now.day + d, m ~/ 60, m % 60);
      if (!at.isAfter(now)) continue;
      out.add(
        PrismOneShot(
          at: at,
          title: s.privatePreviews ? 'Prism' : 'Mood check-in',
          body: s.privatePreviews
              ? 'A gentle reminder.'
              : 'How are you feeling right now? Tap to check in.',
          payload: 'mood',
        ),
      );
    }
  }
  return out;
}

class MoodReminderScheduler {
  MoodReminderScheduler(this.ref);
  final Ref ref;
  Timer? _debounce;
  Timer? _tick;
  bool _busy = false;

  void start() {
    void kick() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), _run);
    }

    ref.listen(moodSettingsProvider, (_, _) => kick(), fireImmediately: true);
    _tick = Timer.periodic(const Duration(hours: 6), (_) => kick());
  }

  void dispose() {
    _debounce?.cancel();
    _tick?.cancel();
  }

  Future<void> _run() async {
    if (_busy || kIsWeb) return;
    _busy = true;
    try {
      await PrismNotify.syncOneShots(
        ref.read(localNotificationServiceProvider),
        base: PrismNotify.moodBase,
        plan: planMoodReminders(ref.read(moodSettingsProvider), DateTime.now()),
        details: PrismNotify.details('prism_mood_reminders', 'Mood check-ins'),
      );
    } catch (e) {
      debugPrint('[Mood] reminders failed: $e');
    } finally {
      _busy = false;
    }
  }
}

final moodReminderSchedulerProvider = Provider<MoodReminderScheduler>((ref) {
  final s = MoodReminderScheduler(ref)..start();
  ref.onDispose(s.dispose);
  return s;
});

/// Starts mood reminders a little after launch.
final moodRemindersBootProvider = Provider<void>((ref) {
  final t = Timer(const Duration(seconds: 55), () {
    if (!ref.mounted) return;
    ref.read(moodReminderSchedulerProvider);
  });
  ref.onDispose(t.cancel);
});

// ── Export / import ──────────────────────────────────────────────────────────

const moodExportFormat = 'prism-mood';

Map<String, Object?> _rec(TrackerRecord r) => {
  'title': r.title,
  'body': ?r.body,
  'memberId': ?r.memberId,
  'fields': r.fields,
  'private': r.isPrivate,
  'at': ?r.occurredAt?.toIso8601String(),
};

/// Everything the Mood Center holds, as JSON-ready maps. Private
/// check-ins and reflections are left out unless [includePrivate].
Map<String, Object?> buildMoodExport({
  required List<MoodEntry> entries,
  required Map<String, MoodMeta> meta,
  List<TrackerRecord> custom = const [],
  List<TrackerRecord> influences = const [],
  List<TrackerRecord> questions = const [],
  List<TrackerRecord> reflections = const [],
  List<TrackerRecord> comfort = const [],
  Map<String, dynamic> settings = const {},
  bool includePrivate = false,
  DateTime? now,
}) {
  bool keep(String id) => includePrivate || !(meta[id]?.isPrivate ?? false);
  return {
    'format': moodExportFormat,
    'version': 1,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'entries': [
      for (final e in entries)
        if (keep(e.id))
          {
            'id': e.id,
            'recordedAt': e.recordedAt.toIso8601String(),
            'mood': e.mood,
            'intensity': e.intensity,
            'emotions': e.emotions,
            'energy': ?e.energy,
            'stress': ?e.stress,
            'sleepQuality': ?e.sleepQuality,
            if (e.bodySensations.isNotEmpty) 'bodySensations': e.bodySensations,
            'note': ?e.note,
            'memberId': ?e.memberId,
            if (meta[e.id] case final m?) ...{
              'details': ({...m.f}..remove('entry')),
              if (m.isPrivate) 'private': true,
            },
          },
    ],
    'customMoods': [for (final r in custom) _rec(r)],
    'influences': [for (final r in influences) _rec(r)],
    'questions': [for (final r in questions) _rec(r)],
    'reflections': [
      for (final r in reflections)
        if (includePrivate || !r.isPrivate) _rec(r),
    ],
    'comfort': [for (final r in comfort) _rec(r)],
    'settings': settings,
  };
}

/// One imported check-in.
MoodDraft draftFromExport(Map<String, dynamic> e) {
  final d = (e['details'] as Map?)?.map((k, v) => MapEntry('$k', v)) ?? {};
  final probe = TrackerRecord(
    id: '',
    kind: MoodKind.meta,
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    modifiedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );
  final m = MoodMeta(probe, d);
  List<String> l(Object? x) => [
    if (x is List)
      for (final v in x) '$v',
  ];
  return MoodDraft(
    emotions: l(e['emotions']),
    primary: m.primary,
    overall: (e['mood'] as num?)?.toInt(),
    scales: {
      ...m.scales,
      if (m.scales[MoodScale.intensity] == null && e['intensity'] is num)
        MoodScale.intensity: (e['intensity'] as num).toInt(),
    },
    duration: m.duration,
    trend: m.trend,
    needs: m.needs,
    influences: m.influences,
    members: m.members.isNotEmpty ? m.members : l([?e['memberId']]),
    attribution: d['attr'] == null
        ? (e['memberId'] == null
              ? MoodAttribution.unattributed
              : MoodAttribution.individual)
        : m.attribution,
    isPrivate: e['private'] == true,
    note: e['note'] as String?,
    answers: m.answers,
    bodySensations: l(e['bodySensations']),
    at: DateTime.tryParse('${e['recordedAt']}')?.toLocal(),
  );
}

/// Imports a Mood Center export. Check-ins already present (same time and
/// feelings) are skipped. Returns how many check-ins were added, or null
/// when [data] isn't a Prism mood export.
Future<int?> importMoodExport(WidgetRef ref, Map<String, dynamic> data) async {
  if (data['format'] != moodExportFormat) return null;
  final actions = ref.read(moodCenterActionsProvider);
  final t = ref.read(trackerNotifierProvider.notifier);
  final existing = ref.read(moodEntriesProvider).value ?? const <MoodEntry>[];
  final seen = {
    for (final e in existing)
      '${e.recordedAt.millisecondsSinceEpoch}|${e.emotions.join(',')}',
  };
  Future<void> recs(String key, String kind) async {
    final have = {
      for (final r
          in ref.read(trackerKindProvider(kind)).value ??
              const <TrackerRecord>[])
        '${r.title}|${r.body}',
    };
    for (final x in (data[key] as List?) ?? const []) {
      if (x is! Map) continue;
      final title = '${x['title'] ?? ''}';
      if (!have.add('$title|${x['body']}')) continue;
      await t.create(
        kind: kind,
        title: title,
        body: x['body'] as String?,
        memberId: x['memberId'] as String?,
        isPrivate: x['private'] == true,
        occurredAt: DateTime.tryParse('${x['at']}'),
        fields:
            (x['fields'] as Map?)?.map((k, v) => MapEntry('$k', v)) ?? const {},
      );
    }
  }

  await recs('customMoods', MoodKind.custom);
  await recs('influences', MoodKind.influence);
  await recs('questions', MoodKind.question);
  await recs('reflections', MoodKind.reflection);
  await recs('comfort', MoodKind.comfort);
  var added = 0;
  for (final x in (data['entries'] as List?) ?? const []) {
    if (x is! Map) continue;
    final d = draftFromExport(x.map((k, v) => MapEntry('$k', v)));
    final key = '${d.at?.millisecondsSinceEpoch}|${d.emotions.join(',')}';
    if (d.at == null || !seen.add(key)) continue;
    if (await actions.save(d) != null) added++;
  }
  return added;
}
