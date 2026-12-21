// Data for the Fronting Statistics center: settings, providers that feed the
// engine from recorded sessions, and formatting helpers.
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_table_ticker_provider.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Tracker kind holding the statistics settings (one record, synced).
const fsSettingsKind = 'fstats.settings';

const fsTabs = <(String, IconData, String, String)>[
  ('overview', Icons.dashboard_outlined, 'Overview', 'Resumen'),
  ('headmates', Icons.people_outline, 'Headmates', 'Integrantes'),
  ('switches', Icons.swap_horiz, 'Switches', 'Cambios'),
  ('patterns', Icons.grid_on_outlined, 'Patterns', 'Patrones'),
  ('cofront', Icons.join_inner, 'Co-fronting', 'Co-frente'),
  ('compare', Icons.compare_arrows, 'Compare', 'Comparar'),
  ('calendar', Icons.calendar_month_outlined, 'Calendar', 'Calendario'),
  ('history', Icons.view_timeline_outlined, 'History', 'Historial'),
  ('presences', Icons.auto_awesome_outlined, 'Presences', 'Presencias'),
];

const fsRanges = <(String, String)>[
  ('7d', '7d'),
  ('30d', '30d'),
  ('90d', '90d'),
  ('1y', '1y'),
  ('all', 'All'),
  ('custom', 'Custom'),
];

/// Overview statistics (id, English, Spanish). Order is the default order.
const fsOverviewStats = <(String, String, String)>[
  ('elapsed', 'Total recorded front time', 'Tiempo de frente registrado'),
  ('sessions', 'Total sessions', 'Sesiones'),
  ('switches', 'Total switches', 'Cambios'),
  ('average', 'Average session', 'Sesión media'),
  ('median', 'Median session', 'Sesión mediana'),
  ('longest', 'Longest session', 'Sesión más larga'),
  ('shortest', 'Shortest session', 'Sesión más corta'),
  ('perDay', 'Switches per day', 'Cambios por día'),
  ('unique', 'Unique fronters', 'Al frente distintos'),
  ('gap', 'Unrecorded time', 'Tiempo sin registrar'),
  ('shared', 'Co-fronting time', 'Tiempo de co-frente'),
  ('solo', 'Solo fronting time', 'Tiempo en solitario'),
  ('headmateHours', 'Combined headmate-hours', 'Horas combinadas'),
  ('activeDay', 'Most switches in a day', 'Día con más cambios'),
  ('unchanged', 'Longest unchanged front', 'Frente sin cambios más largo'),
  ('coverage', 'Logging coverage', 'Cobertura de registros'),
];

/// Overview sections that can be reordered or hidden.
const fsOverviewSections = <(String, String, String)>[
  ('stats', 'Statistics', 'Estadísticas'),
  ('coverage', 'Coverage', 'Cobertura'),
  ('ranking', 'Front time by headmate', 'Tiempo por integrante'),
  ('insights', 'Insights', 'Observaciones'),
  ('heatmap', 'Switching activity', 'Actividad de cambios'),
  ('context', 'Across Prism', 'En todo Prism'),
];

const fsInsightCategories = <(String, String, String)>[
  ('duration', 'Session length', 'Duración de sesiones'),
  ('timeOfDay', 'Time of day', 'Momento del día'),
  ('shared', 'Shared fronting', 'Frente compartido'),
  ('coverage', 'Logging coverage', 'Cobertura'),
  ('switching', 'Switching', 'Cambios'),
  ('firsts', 'Firsts and returns', 'Primeras veces'),
];

/// Statistics settings (stored in one tracker record).
@immutable
class FsSettings {
  const FsSettings(this.record);
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};
  List<String> _ls(String k) => [
    for (final x in (_f[k] as List? ?? const []))
      if (x is String) x,
  ];
  String _s(String k, String d) => _f[k] is String ? _f[k] as String : d;
  bool _b(String k, bool d) => _f[k] is bool ? _f[k] as bool : d;
  int _i(String k, int d) => _f[k] is num ? (_f[k] as num).toInt() : d;

  String get range => _s('range', '30d');
  DateTime? get customFrom => DateTime.tryParse(_s('customFrom', ''));
  DateTime? get customTo => DateTime.tryParse(_s('customTo', ''));
  String get tab => _s('tab', 'overview');

  // Filters.
  Set<String> get excluded => _ls('excluded').toSet();
  String? get groupFilter => _f['group'] as String?;
  Set<String>? get statusFilter {
    final l = _ls('statuses');
    return l.isEmpty ? null : l.toSet();
  }

  bool get includeOngoing => _b('ongoing', true);
  bool get includeArchived => _b('archived', false);
  int get rapidMinutes => _i('rapid', 15);

  // Display.
  /// auto, minutes, hours, days, percent.
  String get unit => _s('unit', 'auto');

  /// member (headmate accents) or theme (theme palette).
  String get colors => _s('colors', 'member');

  /// bars or lines, for trend charts.
  String get trendChart => _s('trend', 'bars');

  /// duration, frequency, name, recent.
  String get sort => _s('sort', 'duration');

  /// elapsed, headmateHours or range: which base headmate percentages use.
  String get percentBase => _s('pctBase', 'headmateHours');
  bool get showUnrecordedNode => _b('unrecordedNode', false);
  Set<String> get hiddenStats => _ls('hiddenStats').toSet();
  List<String> get overviewOrder {
    final saved = [
      for (final k in _ls('overviewOrder'))
        if (fsOverviewSections.any((t) => t.$1 == k)) k,
    ];
    return [
      ...saved,
      for (final t in fsOverviewSections)
        if (!saved.contains(t.$1)) t.$1,
    ];
  }

  Set<String> get hiddenSections => _ls('hiddenSections').toSet();
  List<String> get statOrder {
    final saved = [
      for (final k in _ls('statOrder'))
        if (fsOverviewStats.any((t) => t.$1 == k)) k,
    ];
    return [
      ...saved,
      for (final t in fsOverviewStats)
        if (!saved.contains(t.$1)) t.$1,
    ];
  }

  // Insights.
  bool get insightsOn => _b('insights', true);
  Set<String> get insightCategories {
    final l = _ls('insightCats');
    return l.isEmpty ? {for (final c in fsInsightCategories) c.$1} : l.toSet();
  }

  int get insightMinSessions => _i('insightMin', 3);

  /// few (3), normal (6) or all.
  String get insightFrequency => _s('insightFreq', 'normal');

  // Cross-feature context (off unless chosen; feature ids).
  Set<String> get contextFeatures => _ls('context').toSet();

  // Presets: [{name, filters…}].
  List<Map<String, dynamic>> get presets => [
    for (final x in (_f['presets'] as List? ?? const []))
      if (x is Map && x['name'] is String) Map<String, dynamic>.from(x),
  ];

  // Compare tab.
  DateTime? get compareAFrom => DateTime.tryParse(_s('cmpAFrom', ''));
  DateTime? get compareATo => DateTime.tryParse(_s('cmpATo', ''));
  DateTime? get compareBFrom => DateTime.tryParse(_s('cmpBFrom', ''));
  DateTime? get compareBTo => DateTime.tryParse(_s('cmpBTo', ''));

  /// Filter fields saved in presets.
  static const presetKeys = ['excluded', 'group', 'statuses', 'ongoing', 'archived', 'range', 'customFrom', 'customTo'];

  /// Changes whenever a setting that affects the numbers changes.
  String get computeKey =>
      [excluded.toList()..sort(), groupFilter, statusFilter?.toList()?..sort(), includeOngoing, includeArchived].join('/');
}

Future<void> fsSave(WidgetRef ref, Map<String, Object?> changes) async {
  final s = ref.read(fsSettingsProvider);
  final n = ref.read(trackerNotifierProvider.notifier);
  if (s.record == null) {
    await n.create(kind: fsSettingsKind, fields: {for (final e in changes.entries) if (e.value != null) e.key: e.value});
  } else {
    await n.save(s.record!.withFields(changes));
  }
}

final fsSettingsProvider = Provider<FsSettings>((ref) {
  final list = ref.watch(trackerKindProvider(fsSettingsKind)).value ?? const <TrackerRecord>[];
  if (list.isEmpty) return const FsSettings(null);
  return FsSettings((list.toList()..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt))).first);
});

/// Every recorded fronting and sleep session, re-read when the table changes
/// (so edits to history update every statistic straight away).
class FsSource {
  const FsSource(this.sessions, this.sleeps);
  final List<FsSession> sessions;
  final List<FsSpan> sleeps;
  DateTime? get earliest => sessions.isEmpty ? null : sessions.map((s) => s.start).reduce((a, b) => a.isBefore(b) ? a : b);
}

final fsSourceProvider = FutureProvider<FsSource>((ref) async {
  ref.watch(frontingTableTickerProvider);
  final dao = ref.watch(frontingSessionsDaoProvider);
  final rows = await dao.getFrontingSessions();
  final sleepRows = await dao.getSleepSessionsInRange(DateTime(1970), DateTime.now().add(const Duration(days: 1)));
  final now = DateTime.now();
  return FsSource(
    [
      for (final dynamic r in rows)
        if (r.memberId != null)
          FsSession(
            id: r.id as String,
            memberId: r.memberId as String,
            start: r.startTime as DateTime,
            end: r.endTime as DateTime?,
            notes: r.notes as String?,
          ),
    ],
    [for (final dynamic r in sleepRows) FsSpan(r.startTime as DateTime, (r.endTime as DateTime?) ?? now)],
  );
});

final fsRolesProvider = Provider<List<FsRole>>((ref) {
  final recs = ref.watch(trackerKindProvider(TrackerKind.frontRole)).value ?? const <TrackerRecord>[];
  return [
    for (final r in recs)
      if (r.memberId != null && r.fields['status'] is String)
        FsRole(memberId: r.memberId!, at: r.occurredAt ?? r.createdAt, statusId: r.fields['status'] as String),
  ];
});

/// Every headmate by id, archived ones included.
final fsMembersProvider = Provider<Map<String, Member>>((ref) {
  final all = ref.watch(allMembersProvider).value ?? const <Member>[];
  return {
    for (final m in all)
      if (!m.isDeleted) m.id: m,
  };
});

/// A group or subsystem with its members.
class FsGroup {
  const FsGroup(this.id, this.name, this.members, {this.color, this.subsystem = false});
  final String id;
  final String name;
  final Set<String> members;
  final Color? color;
  final bool subsystem;
}

final fsGroupsProvider = Provider<Map<String, FsGroup>>((ref) {
  final groups = ref.watch(allGroupsProvider).value ?? const [];
  final entries = ref.watch(allGroupEntriesProvider).value ?? const [];
  final out = <String, FsGroup>{};
  for (final g in groups) {
    out['g:${g.id}'] = FsGroup(
      'g:${g.id}',
      g.name,
      {
        for (final e in entries)
          if (e.groupId == g.id) e.memberId,
      },
      color: g.colorHex == null ? null : AppColors.fromHex(g.colorHex!),
    );
  }
  final subs = ref.watch(subsystemsProvider);
  final memberships = ref.watch(subMembershipsProvider);
  for (final s in subs) {
    out['s:${s.id}'] = FsGroup(
      's:${s.id}',
      s.title,
      {
        for (final m in memberships)
          if (m.subsystemId == s.id) m.memberId,
      },
      color: Color(SubSettings(s).color),
      subsystem: true,
    );
  }
  out.removeWhere((_, g) => g.members.isEmpty);
  return out;
});

/// Resolved current range.
class FsRange {
  const FsRange(this.from, this.to, {this.all = false});
  final DateTime from;
  final DateTime to;
  final bool all;
  @override
  bool operator ==(Object other) => other is FsRange && other.from == from && other.to == to && other.all == all;
  @override
  int get hashCode => Object.hash(from, to, all);
}

DateTime _midnight(DateTime d) => DateTime(d.year, d.month, d.day);

FsRange fsResolveRange(FsSettings s, DateTime now, DateTime? earliest) {
  final today = _midnight(now);
  switch (s.range) {
    case '7d':
      return FsRange(today.subtract(const Duration(days: 6)), now);
    case '90d':
      return FsRange(today.subtract(const Duration(days: 89)), now);
    case '1y':
      return FsRange(today.subtract(const Duration(days: 364)), now);
    case 'all':
      return FsRange(earliest ?? today.subtract(const Duration(days: 29)), now, all: true);
    case 'custom':
      final a = s.customFrom ?? today.subtract(const Duration(days: 29));
      final b = s.customTo ?? today;
      return FsRange(_midnight(a), _midnight(b).add(const Duration(days: 1)));
    default:
      return FsRange(today.subtract(const Duration(days: 29)), now);
  }
}

/// Minute ticker so ongoing sessions keep moving without a rebuild storm.
final fsNowProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

final fsRangeProvider = Provider<FsRange>((ref) {
  final s = ref.watch(fsSettingsProvider);
  final now = ref.watch(fsNowProvider).value ?? DateTime.now();
  final earliest = ref.watch(fsSourceProvider).value?.earliest;
  return fsResolveRange(s, DateTime(now.year, now.month, now.day, now.hour, now.minute), earliest);
});

/// The members included by the current filters (null: everyone).
Set<String>? fsIncludedMembers(FsSettings s, Map<String, Member> members, Map<String, FsGroup> groups) {
  final group = s.groupFilter == null ? null : groups[s.groupFilter];
  final out = <String>{
    for (final m in members.values)
      if (!s.excluded.contains(m.id) &&
          (s.includeArchived || m.isActive) &&
          (group == null || group.members.contains(m.id)))
        m.id,
  };
  if (s.excluded.isEmpty && s.includeArchived && group == null) return null;
  return out;
}

FsReport _computeInIsolate(FsInput i) => computeFrontingStats(i);

/// Statistics for any range with the current filters.
final fsReportProvider = FutureProvider.autoDispose.family<FsReport, FsRange>((ref, range) async {
  final src = await ref.watch(fsSourceProvider.future);
  final s = ref.watch(fsSettingsProvider);
  ref.watch(fsSettingsProvider.select((x) => x.computeKey));
  final members = ref.watch(fsMembersProvider);
  final groups = ref.watch(fsGroupsProvider);
  final types = ref.watch(frontStatusTypesProvider);
  final input = FsInput(
    sessions: src.sessions,
    sleeps: src.sleeps,
    roles: ref.watch(fsRolesProvider),
    awarenessStatuses: {
      for (final t in types)
        if (!t.activeFronting) t.id,
    },
    from: range.from,
    to: range.to,
    now: DateTime.now(),
    includeOngoing: s.includeOngoing,
    members: fsIncludedMembers(s, members, groups),
    statusFilter: s.statusFilter,
    groups: {for (final g in groups.values) g.id: g.members},
    rapidWindow: Duration(minutes: s.rapidMinutes),
  );
  if (src.sessions.length < 1500 || kIsWeb) return computeFrontingStats(input);
  return compute(_computeInIsolate, input);
});

/// The selected range and the previous range of the same length.
final fsCurrentReportProvider = Provider<AsyncValue<FsReport>>((ref) => ref.watch(fsReportProvider(ref.watch(fsRangeProvider))));

final fsPreviousReportProvider = Provider<FsReport?>((ref) {
  final r = ref.watch(fsRangeProvider);
  if (r.all) return null;
  final (a, b) = fsPreviousRange(r.from, r.to);
  return ref.watch(fsReportProvider(FsRange(a, b))).value;
});

// ── Formatting ───────────────────────────────────────────────────────────────

/// A duration in the chosen unit. "percent" falls back to auto for absolute
/// values (callers show percentages separately).
String fsDur(Duration d, [String unit = 'auto']) {
  final mins = d.inSeconds / 60;
  switch (unit) {
    case 'minutes':
      return '${mins.round()}m';
    case 'hours':
      final h = mins / 60;
      return h >= 10 ? '${h.round()}h' : '${h.toStringAsFixed(1)}h';
    case 'days':
      final dd = mins / 1440;
      return dd >= 10 ? '${dd.round()}d' : '${dd.toStringAsFixed(1)}d';
  }
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  if (d.inMinutes > 0) return '${d.inMinutes}m';
  return d.inSeconds > 0 ? '<1m' : '0m';
}

String fsPct(double f, {int digits = 1}) => '${(f * 100).toStringAsFixed(f * 100 >= 10 ? 0 : digits)}%';

String fsWeekdayName(BuildContext context, int weekday, {bool short = false}) {
  const en = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const es = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  final n = tr(context, en[weekday - 1], es[weekday - 1]);
  return short ? n.substring(0, 3) : n;
}

String fsDayPartName(BuildContext context, int i) => [
  tr(context, 'Morning', 'Mañana'),
  tr(context, 'Afternoon', 'Tarde'),
  tr(context, 'Evening', 'Noche'),
  tr(context, 'Night', 'Madrugada'),
][i];

String fsMonthLabel(BuildContext context, String key, {bool short = true}) {
  final p = key.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]));
  return DateFormat(short ? 'MMM yy' : 'MMMM yyyy', Localizations.localeOf(context).toLanguageTag()).format(d);
}

String fsDate(BuildContext context, DateTime d, {bool time = false}) => DateFormat(
  time ? 'MMM d, HH:mm' : 'MMM d, yyyy',
  Localizations.localeOf(context).toLanguageTag(),
).format(d);

/// Month keys between two dates, inclusive.
List<String> fsMonthsBetween(DateTime a, DateTime b) {
  final out = <String>[];
  var d = DateTime(a.year, a.month);
  while (!d.isAfter(b)) {
    out.add(fsMonthKey(d));
    d = DateTime(d.year, d.month + 1);
  }
  return out;
}

// ── Headmates ────────────────────────────────────────────────────────────────

/// A headmate's colour: their own accent, or a palette colour by position.
Color fsMemberColor(BuildContext context, Member? m, int index, {String mode = 'member'}) {
  final t = Theme.of(context);
  if (mode == 'member' && m != null && m.customColorEnabled && m.customColorHex != null) {
    return AppColors.fromHex(m.customColorHex!);
  }
  return AppColors.generatedColor(index, t.colorScheme.primary, t.brightness);
}

String fsMemberName(Member? m) => m == null ? '…' : (m.displayName?.trim().isNotEmpty == true ? m.displayName! : m.name);

/// Stable colour lookup for every headmate in a report.
Map<String, Color> fsColors(BuildContext context, FsSettings s, Map<String, Member> members, Iterable<String> ids) {
  final sorted = ids.toList()
    ..sort((a, b) => (members[a]?.displayOrder ?? 0).compareTo(members[b]?.displayOrder ?? 0));
  return {for (final (i, id) in sorted.indexed) id: fsMemberColor(context, members[id], i, mode: s.colors)};
}

/// Sorted member stats per the chosen sort.
List<FsMemberStats> fsSorted(FsReport r, FsSettings s, Map<String, Member> members) {
  final l = r.members.values.where((m) => m.total > Duration.zero || m.awareness > Duration.zero).toList();
  switch (s.sort) {
    case 'frequency':
      l.sort((a, b) => b.sessions.compareTo(a.sessions));
    case 'name':
      l.sort((a, b) => fsMemberName(members[a.memberId]).toLowerCase().compareTo(fsMemberName(members[b.memberId]).toLowerCase()));
    case 'recent':
      l.sort((a, b) => (b.last ?? DateTime(0)).compareTo(a.last ?? DateTime(0)));
    default:
      l.sort((a, b) => b.total.compareTo(a.total));
  }
  return l;
}

/// Share for one headmate using the chosen base.
double fsShare(FsReport r, String id, String base) => switch (base) {
  'elapsed' => r.shareOfElapsed(id),
  'range' => r.shareOfRange(id),
  _ => r.shareOfHeadmateHours(id),
};

String fsBaseLabel(BuildContext context, String base) => switch (base) {
  'elapsed' => tr(context, 'of recorded elapsed time (can add up to more than 100%)', 'del tiempo transcurrido registrado (puede sumar más del 100 %)'),
  'range' => tr(context, 'of the whole period', 'de todo el periodo'),
  _ => tr(context, 'of combined headmate-hours (adds up to 100%)', 'de las horas combinadas (suma 100 %)'),
};

/// Status display name.
String fsStatusName(List<FrontStatusType> types, String id) => statusById(types, id)?.name ?? id;
