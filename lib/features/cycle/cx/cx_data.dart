import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/cycle_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_engine.dart';
import 'package:prism_plurality/features/cycle/providers/cycle_providers.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_stats.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

export 'package:prism_plurality/features/cycle/cx/cx_engine.dart';

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const [];

final cxSettingsProvider = Provider<CxSettings>((ref) => CxSettings(_kind(ref, CxKind.settings).firstOrNull));

/// Who is looking: used for private logs.
final cxViewerProvider = Provider<String?>(
  (ref) => ref.watch(primaryFronterIdProvider) ?? ref.watch(currentFronterProvider).value?.id,
);

final cxAllLogsProvider = Provider<List<CxLog>>(
  (ref) => [for (final r in _kind(ref, CxKind.log)) CxLog(r)]..sort((a, b) => a.date.compareTo(b.date)),
);

/// Logs the current viewer may see (private logs only for their author).
final cxLogsProvider = Provider<List<CxLog>>((ref) {
  final viewer = ref.watch(cxViewerProvider);
  return [
    for (final l in ref.watch(cxAllLogsProvider))
      if (l.visibleTo(viewer)) l,
  ];
});

final cxHiddenCountProvider = Provider<int>(
  (ref) => ref.watch(cxAllLogsProvider).length - ref.watch(cxLogsProvider).length,
);

final cxMemberNotesProvider = Provider<List<CxMemberNotes>>(
  (ref) => [for (final r in _kind(ref, CxKind.member)) CxMemberNotes(r)],
);

final cxRemindersProvider = Provider<List<CxReminder>>(
  (ref) => [for (final r in _kind(ref, CxKind.reminder)) CxReminder(r)],
);

/// User-made symptoms (record titles), shared with the older Insights page.
final cxCustomSymptomsProvider = Provider<List<TrackerRecord>>((ref) => _kind(ref, cycleSymptomKind));

final cxForecastProvider = Provider<CxForecast>((ref) {
  final s = ref.watch(cxSettingsProvider);
  return CxForecast.compute(
    stats: ref.watch(cycleStatsProvider),
    byDate: ref.watch(cycleEntriesByDateProvider),
    today: DateTime.now(),
    enabled: s.predictions,
    fertile: s.fertile,
  );
});

const _phaseNamesEn = {
  'menstrual': 'Menstrual',
  'follicular': 'Follicular',
  'ovulation': 'Ovulatory',
  'luteal': 'Luteal',
};
const _phaseNamesEs = {
  'menstrual': 'Menstrual',
  'follicular': 'Folicular',
  'ovulation': 'Ovulatoria',
  'luteal': 'Lútea',
};

/// Phases in effect for a language code (`en` / `es`): custom phase records
/// if any, else defaults sized to the forecast; names/colours from settings.
final cxPhasesProvider = Provider.family<List<CyclePhase>, String>((ref, lang) {
  final f = ref.watch(cxForecastProvider);
  return cxPhases(
    forecast: f,
    averagePeriod: ref.watch(cycleStatsProvider).averagePeriodLength,
    defaultNames: lang == 'es' ? _phaseNamesEs : _phaseNamesEn,
    settings: ref.watch(cxSettingsProvider),
    custom: customPhases(_kind(ref, TrackerKind.cyclePhase)),
  );
});

final cxCyclesProvider = Provider<List<CxCycle>>(
  (ref) => cxCycles(ref.watch(cycleStatsProvider), ref.watch(cycleEntriesByDateProvider)),
);

final cxDayIndexProvider = Provider<Map<String, CxDayData>>(
  (ref) => cxDayIndex(ref.watch(cycleEntriesByDateProvider), ref.watch(cxLogsProvider)),
);

/// Night sleep quality (1–5) keyed by the date the night ended.
final cxSleepByDayProvider = Provider<Map<String, int>>((ref) {
  final nights = ref.watch(sleepNightsProvider).value ?? const [];
  return {
    for (final n in nights)
      if (n.quality != null && n.end != null) CycleStats.dateKey(n.end!): n.quality!,
  };
});

/// Average mood (1–5) per day from Mood check-ins.
final cxMoodByDayProvider = Provider<Map<String, double>>((ref) {
  final moods = ref.watch(moodEntriesProvider).value ?? const [];
  final sums = <String, (double, int)>{};
  for (final m in moods) {
    final k = CycleStats.dateKey(m.recordedAt.toLocal());
    final p = sums[k] ?? (0.0, 0);
    sums[k] = (p.$1 + m.mood, p.$2 + 1);
  }
  return {for (final e in sums.entries) e.key: e.value.$1 / e.value.$2};
});

final cxActionsProvider = Provider<CxActions>(CxActions.new);

class CxActions {
  CxActions(this.ref);
  final Ref ref;
  static const _uuid = Uuid();

  TrackerNotifier get _n => ref.read(trackerNotifierProvider.notifier);

  /// Default headmate for a new log: the fronter, when auto-attribution is on.
  String? defaultMember() => ref.read(cxSettingsProvider).autoAttribute ? ref.read(cxViewerProvider) : null;

  Future<TrackerRecord> saveLog({
    CxLog? existing,
    required DateTime day,
    DateTime? start,
    DateTime? end,
    String? memberId,
    List<String> members = const [],
    bool isPrivate = false,
    required Map<String, Object?> fields,
    String? note,
  }) async {
    final key = CycleStats.dateKey(day);
    final previous = existing == null ? null : CxLog(existing.record);
    late TrackerRecord saved;
    if (existing == null) {
      saved = await _n.create(
        kind: CxKind.log,
        title: key,
        body: note,
        occurredAt: start,
        endedAt: end,
        memberId: memberId,
        isPrivate: isPrivate,
        fields: {...fields, if (members.isNotEmpty) 'members': members},
      );
    } else {
      saved = existing.record
          .copyWith(
            title: key,
            body: note,
            occurredAt: start,
            endedAt: end,
            memberId: memberId,
            isPrivate: isPrivate,
          )
          .replacingFields({
            ...existing.record.fields,
            ...fields,
            'members': members.isEmpty ? null : members,
          });
      await _n.save(saved);
      if (previous != null && previous.date != key) await syncDay(previous.date, removed: previous);
    }
    await syncDay(key);
    return saved;
  }

  Future<void> deleteLog(CxLog log) async {
    await _n.delete(log.id);
    await syncDay(log.date, removed: log);
  }

  /// Keeps the shared day record in step with its logs: the day's flow is
  /// the heaviest logged, and log symptoms are listed on the day so older
  /// views (daily insights, correlations) still see them.
  Future<void> syncDay(String key, {CxLog? removed}) async {
    final day = DateTime.tryParse(key);
    if (day == null) return;
    final logs = [
      for (final l in ref.read(cxAllLogsProvider))
        if (l.date == key && l.id != removed?.id) l,
    ];
    final entry = ref.read(cycleEntriesByDateProvider)[key];
    final flows = [for (final l in logs) ?l.flow];
    var flow = entry?.flow ?? 0;
    if (flows.isNotEmpty) {
      flow = flows.reduce((a, b) => a > b ? a : b);
    } else if (removed?.flow != null && removed!.flow == flow) {
      flow = 0;
    }
    final logSym = {for (final l in logs) ...l.symptoms.keys};
    final sym = {...?entry?.symptoms}..removeAll(removed?.symptoms.keys ?? const <String>[]);
    sym.addAll(logSym);
    final same =
        entry != null &&
        entry.flow == flow &&
        entry.symptoms.toSet().containsAll(sym) &&
        sym.containsAll(entry.symptoms);
    if (same || (entry == null && flow == 0 && sym.isEmpty)) return;
    await ref
        .read(cycleNotifierProvider.notifier)
        .saveDay(
          day,
          flow: flow,
          symptoms: sym.toList()..sort(),
          note: entry?.note,
          memberId: entry?.memberId,
        );
  }

  /// Sets the shared bleeding level for a single day (quick logging).
  Future<void> setDayFlow(DateTime day, int flow, {String? note}) async {
    final entry = ref.read(cycleEntriesByDateProvider)[CycleStats.dateKey(day)];
    await ref
        .read(cycleNotifierProvider.notifier)
        .saveDay(day, flow: flow, symptoms: entry?.symptoms ?? const [], note: note ?? entry?.note);
  }

  /// Records a period from [start] to [end] (inclusive). Days that already
  /// have a heavier recorded flow keep it.
  Future<void> markPeriod(DateTime start, DateTime end, {int flow = 3}) async {
    for (var d = cxDay(start); !d.isAfter(cxDay(end)); d = cxAdd(d, 1)) {
      final e = ref.read(cycleEntriesByDateProvider)[CycleStats.dateKey(d)];
      if ((e?.flow ?? 0) >= 2) continue;
      await setDayFlow(d, flow);
    }
  }

  /// Removes recorded bleeding from [start]..[end]; symptoms and notes stay.
  Future<void> clearPeriod(DateTime start, DateTime end) async {
    for (var d = cxDay(start); !d.isAfter(cxDay(end)); d = cxAdd(d, 1)) {
      final key = CycleStats.dateKey(d);
      if ((ref.read(cycleEntriesByDateProvider)[key]?.flow ?? 0) == 0) continue;
      await setDayFlow(d, 0);
      for (final l in ref.read(cxAllLogsProvider).where((l) => l.date == key && l.flow != null)) {
        await _n.save(l.record.withFields({'flow': null}));
      }
    }
  }

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final r = ref.read(cxSettingsProvider).record;
    if (r == null) {
      await _n.create(
        kind: CxKind.settings,
        title: 'settings',
        fields: {...changes}..removeWhere((_, v) => v == null),
      );
    } else {
      await _n.save(r.withFields(changes));
    }
  }

  Future<void> saveMemberNotes(
    String memberId, {
    String? notes,
    List<String> comfort = const [],
    bool isPrivate = false,
  }) async {
    final r = ref.read(cxMemberNotesProvider).where((m) => m.memberId == memberId).firstOrNull?.record;
    if (r == null) {
      await _n.create(
        kind: CxKind.member,
        title: memberId,
        body: notes,
        memberId: memberId,
        isPrivate: isPrivate,
        fields: {'comfort': comfort},
      );
    } else {
      await _n.save(r.copyWith(body: notes, isPrivate: isPrivate).withFields({'comfort': comfort}));
    }
  }

  Future<void> saveReminder({
    CxReminder? existing,
    required Map<String, Object?> fields,
    String title = '',
    String? body,
  }) async {
    if (existing == null) {
      await _n.create(kind: CxKind.reminder, title: title, body: body, fields: fields);
    } else {
      await _n.save(existing.record.copyWith(title: title, body: body).withFields(fields));
    }
  }

  Future<void> deleteReminder(CxReminder r) => _n.delete(r.id);

  Future<void> addCustomSymptom(String name) async {
    final t = name.trim();
    if (t.isEmpty) return;
    final exists = ref.read(cxCustomSymptomsProvider).any((x) => x.title.toLowerCase() == t.toLowerCase());
    if (!exists) await _n.create(kind: cycleSymptomKind, title: t);
  }

  Future<void> deleteCustomSymptom(TrackerRecord r) => _n.delete(r.id);

  /// Creates a cycle entry id for direct repo writes (import paths).
  static String newId() => _uuid.v4();

  /// Deletes every cycle log (not the shared day records) — used by the
  /// "delete logs" data option.
  Future<int> deleteAllLogs() async {
    final all = ref.read(cxAllLogsProvider);
    for (final l in all) {
      await _n.delete(l.id);
    }
    return all.length;
  }

  Future<void> deleteDayRecord(CycleEntry e) => ref.read(cycleEntryRepositoryProvider).delete(e.id);
}

// ─────────────────────────────── Export ──────────────────────────────────

/// Cycles and logs as CSV (one row per day with anything recorded).
String cxExportCsv(
  Map<String, CxDayData> days,
  List<CxCycle> cycles, {
  Map<String, String> memberNames = const {},
}) {
  String q(Object? v) {
    final s = v?.toString() ?? '';
    return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final starts = [for (final c in cycles) c.start];
  final b = StringBuffer('date,cycle_day,flow,symptoms,feelings,notes,headmates\n');
  final keys = days.keys.toList()..sort();
  for (final k in keys) {
    final d = days[k]!;
    if (!d.hasAnything) continue;
    final sym = d.symptoms.entries
        .map((e) => '${cxSymptomLabels[e.key]?.$1 ?? e.key}(${e.value})')
        .join('; ');
    final feel = <String>{
      for (final l in d.logs)
        for (final e in l.feelings.entries) '${cxFeelings[e.key]?.$1 ?? e.key}=${e.value}',
    }.join('; ');
    final notes = [?d.entry?.note, for (final l in d.logs) ?l.note].join(' | ');
    final who = {for (final l in d.logs) ...l.members}.map((m) => memberNames[m] ?? m).join('; ');
    b.writeln([k, cycleDayOn(d.day, starts) ?? '', d.flow, q(sym), q(feel), q(notes), q(who)].join(','));
  }
  return b.toString();
}

String cxExportJson(Map<String, CxDayData> days, List<CxCycle> cycles) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': 'prism-cycle',
      'version': 1,
      'cycles': [
        for (final c in cycles)
          {
            'start': CycleStats.dateKey(c.start),
            if (c.end != null) 'end': CycleStats.dateKey(c.end!),
            'length': c.length,
            'periodDays': c.periodDays,
          },
      ],
      'days': [
        for (final k in (days.keys.toList()..sort()))
          if (days[k]!.hasAnything)
            {
              'date': k,
              'flow': days[k]!.flow,
              if (days[k]!.entry?.note != null) 'note': days[k]!.entry!.note,
              'symptoms': days[k]!.symptoms,
              'logs': [
                for (final l in days[k]!.logs)
                  {
                    if (l.start != null) 'start': l.start!.toIso8601String(),
                    if (l.end != null) 'end': l.end!.toIso8601String(),
                    if (l.flow != null) 'flow': l.flow,
                    if (l.symptoms.isNotEmpty) 'symptoms': l.symptoms,
                    if (l.feelings.isNotEmpty) 'feelings': l.feelings,
                    if (l.note != null) 'note': l.note,
                    if (l.members.isNotEmpty) 'headmates': l.members,
                  },
              ],
            },
      ],
    });
