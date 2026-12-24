import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/preferences/dashboard_preferences.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/home/widgets/home_dashboard.dart' show dashboardWidgetsProvider;
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Home sections. The new sections sit alongside the older dashboard cards
/// (whose ids come from [DashboardWidgetId]) in one ordered list.
abstract final class HomeSection {
  static const welcome = 'welcome';
  static const fronting = 'fronting_hero';
  static const stories = DashboardWidgetId.stories;
  static const statusBoard = 'status_board';
  static const dock = DashboardWidgetId.quickActions;
  static const today = 'today_glance';
  static const upcoming = 'upcoming';
  static const motto = 'motto';
  static const music = 'music';
  static const activity = 'activity';
  static const discord = 'discord';

  static const added = [welcome, fronting, statusBoard, today, upcoming, motto, music, activity, discord];

  /// Every section Home can show, in the default order.
  static const all = [
    welcome,
    fronting,
    stories,
    dock,
    today,
    upcoming,
    motto,
    music,
    statusBoard,
    DashboardWidgetId.now,
    DashboardWidgetId.frontingRoles,
    DashboardWidgetId.events,
    DashboardWidgetId.birthdays,
    DashboardWidgetId.howWeFeel,
    DashboardWidgetId.insight,
    DashboardWidgetId.sleep,
    DashboardWidgetId.cycle,
    DashboardWidgetId.journal,
    DashboardWidgetId.statuses,
    DashboardWidgetId.hydration,
    DashboardWidgetId.availability,
    DashboardWidgetId.automation,
    DashboardWidgetId.health,
    DashboardWidgetId.fitness,
    DashboardWidgetId.companion,
    DashboardWidgetId.memoryOfDay,
    DashboardWidgetId.wrapped,
    DashboardWidgetId.passportStamps,
    DashboardWidgetId.habitat,
    DashboardWidgetId.rooms,
    DashboardWidgetId.yumeCountdown,
    DashboardWidgetId.schoolToday,
    DashboardWidgetId.pollsToday,
    DashboardWidgetId.achievements,
    DashboardWidgetId.stats,
    activity,
    discord,
  ];

  /// Sections that may sit side by side on wide screens.
  static const pairable = {today, upcoming, motto, music};
}

/// Card size in the Home grid.
abstract final class HomeSize {
  static const compact = 'compact';
  static const regular = 'regular';
  static const large = 'large';
  static const values = [compact, regular, large];
}

abstract final class HomeDensity {
  static const compact = 'compact';
  static const comfortable = 'comfortable';
  static const spacious = 'spacious';
  static const values = [compact, comfortable, spacious];

  static double gap(String d) => switch (d) {
    compact => 6,
    spacious => 16,
    _ => 10,
  };
}

/// How the Currently Fronting card is drawn.
abstract final class FrontingStyle {
  static const hero = 'hero';
  static const compact = 'compact';
  static const grid = 'grid';
  static const list = 'list';
  static const values = [hero, compact, grid, list];
}

/// One Home arrangement: which sections, in what order, how big, with what
/// titles. Saved as JSON in the Home settings record.
class HomeLayout {
  const HomeLayout({
    required this.order,
    this.hidden = const {},
    this.sizes = const {},
    this.titles = const {},
    this.density = HomeDensity.comfortable,
    this.frontingStyle = FrontingStyle.hero,
    this.preset,
  });

  final List<String> order;
  final Set<String> hidden;
  final Map<String, String> sizes;
  final Map<String, String> titles;
  final String density;
  final String frontingStyle;

  /// The preset this layout came from, if it hasn't been changed since.
  final String? preset;

  List<String> get visible => [for (final id in order) if (!hidden.contains(id)) id];

  String sizeOf(String id) => sizes[id] ?? HomeSize.regular;

  HomeLayout copyWith({
    List<String>? order,
    Set<String>? hidden,
    Map<String, String>? sizes,
    Map<String, String>? titles,
    String? density,
    String? frontingStyle,
    String? preset,
    bool clearPreset = false,
  }) => HomeLayout(
    order: order ?? this.order,
    hidden: hidden ?? this.hidden,
    sizes: sizes ?? this.sizes,
    titles: titles ?? this.titles,
    density: density ?? this.density,
    frontingStyle: frontingStyle ?? this.frontingStyle,
    preset: clearPreset ? null : (preset ?? this.preset),
  );

  HomeLayout toggled(String id) {
    final h = {...hidden};
    h.contains(id) ? h.remove(id) : h.add(id);
    return copyWith(hidden: h, clearPreset: true);
  }

  HomeLayout moved(int from, int to) {
    final o = [...order];
    final id = o.removeAt(from);
    o.insert(to.clamp(0, o.length), id);
    return copyWith(order: o, clearPreset: true);
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'order': order,
    'hidden': hidden.toList(),
    if (sizes.isNotEmpty) 'sizes': sizes,
    if (titles.isNotEmpty) 'titles': titles,
    'density': density,
    'fronting': frontingStyle,
    if (preset != null) 'preset': preset,
  };

  /// Reads a saved layout. Unknown section ids are dropped, and sections
  /// added in later versions are appended hidden so nothing appears
  /// unannounced.
  static HomeLayout? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final order = [
      for (final x in (raw['order'] as List?) ?? const [])
        if (x is String && HomeSection.all.contains(x)) x,
    ];
    if (order.isEmpty) return null;
    final seen = order.toSet();
    final missing = [for (final id in HomeSection.all) if (!seen.contains(id)) id];
    Map<String, String> strMap(Object? m) => {
      if (m is Map)
        for (final e in m.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
    return HomeLayout(
      order: [...order, ...missing],
      hidden: {
        for (final x in (raw['hidden'] as List?) ?? const []) if (x is String) x,
        ...missing,
      },
      sizes: strMap(raw['sizes']),
      titles: strMap(raw['titles']),
      density: HomeDensity.values.contains(raw['density']) ? raw['density'] as String : HomeDensity.comfortable,
      frontingStyle: FrontingStyle.values.contains(raw['fronting'])
          ? raw['fronting'] as String
          : FrontingStyle.hero,
      preset: raw['preset'] as String?,
    );
  }
}

/// The first layout for someone upgrading: the cards they already chose,
/// in their order, with the new sections around them.
HomeLayout migrateLegacyLayout(List<String> legacy) {
  final cards = [
    for (final id in legacy)
      if (HomeSection.all.contains(id) && id != HomeSection.stories && id != HomeSection.dock) id,
  ];
  final head = [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.stories,
    HomeSection.dock,
    HomeSection.today,
    HomeSection.upcoming,
    HomeSection.motto,
    HomeSection.music,
  ];
  final order = <String>[
    ...head,
    ...cards,
    for (final id in HomeSection.all)
      if (!head.contains(id) && !cards.contains(id)) id,
  ];
  final legacySet = legacy.toSet();
  final hidden = <String>{
    for (final id in order)
      if (!HomeSection.added.contains(id) && !legacySet.contains(id)) id,
    // The old four-number stats card stays off unless it was already on.
    if (!legacySet.contains(DashboardWidgetId.stats)) DashboardWidgetId.stats,
    HomeSection.statusBoard,
  };
  return HomeLayout(order: order, hidden: hidden);
}

// ───────────────────────────── Presets ─────────────────────────────

abstract final class HomePreset {
  static const minimal = 'minimal';
  static const planner = 'planner';
  static const social = 'social';
  static const journal = 'journal';
  static const productivity = 'productivity';
  static const cozy = 'cozy';
  static const fronting = 'fronting';
  static const timeline = 'timeline';
  static const creative = 'creative';
  static const compact = 'compact';
  static const school = 'school';
  static const custom = 'custom';

  static const all = [
    minimal,
    planner,
    social,
    journal,
    productivity,
    cozy,
    fronting,
    timeline,
    creative,
    compact,
    school,
    custom,
  ];
}

HomeLayout _preset(
  String id,
  List<String> shown, {
  String density = HomeDensity.comfortable,
  String fronting = FrontingStyle.hero,
  Map<String, String> sizes = const {},
}) {
  final rest = [for (final s in HomeSection.all) if (!shown.contains(s)) s];
  return HomeLayout(
    order: [...shown, ...rest],
    hidden: rest.toSet(),
    density: density,
    frontingStyle: fronting,
    sizes: sizes,
    preset: id,
  );
}

/// A preset layout. "Fully Custom" keeps [current] and only marks it custom.
HomeLayout presetLayout(String id, {HomeLayout? current}) => switch (id) {
  HomePreset.minimal => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.dock,
  ], fronting: FrontingStyle.compact),
  HomePreset.planner => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.today,
    HomeSection.upcoming,
    DashboardWidgetId.events,
    DashboardWidgetId.birthdays,
    HomeSection.dock,
    DashboardWidgetId.now,
  ], fronting: FrontingStyle.compact),
  HomePreset.social => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.stories,
    HomeSection.statusBoard,
    DashboardWidgetId.statuses,
    DashboardWidgetId.pollsToday,
    HomeSection.activity,
  ], fronting: FrontingStyle.grid),
  HomePreset.journal => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    DashboardWidgetId.journal,
    DashboardWidgetId.howWeFeel,
    HomeSection.motto,
    DashboardWidgetId.memoryOfDay,
    HomeSection.activity,
  ], fronting: FrontingStyle.compact),
  HomePreset.productivity => _preset(id, [
    HomeSection.welcome,
    HomeSection.dock,
    HomeSection.today,
    HomeSection.upcoming,
    DashboardWidgetId.now,
    DashboardWidgetId.automation,
    HomeSection.fronting,
  ], density: HomeDensity.compact, fronting: FrontingStyle.list),
  HomePreset.cozy => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.motto,
    DashboardWidgetId.companion,
    DashboardWidgetId.habitat,
    HomeSection.music,
    DashboardWidgetId.rooms,
    HomeSection.stories,
  ], density: HomeDensity.spacious, sizes: {DashboardWidgetId.companion: HomeSize.large}),
  HomePreset.fronting => _preset(id, [
    HomeSection.fronting,
    HomeSection.statusBoard,
    DashboardWidgetId.frontingRoles,
    HomeSection.stories,
    DashboardWidgetId.availability,
    HomeSection.activity,
  ], fronting: FrontingStyle.hero, sizes: {HomeSection.fronting: HomeSize.large}),
  HomePreset.timeline => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.activity,
  ], fronting: FrontingStyle.compact, sizes: {HomeSection.activity: HomeSize.large}),
  HomePreset.creative => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.motto,
    HomeSection.music,
    DashboardWidgetId.yumeCountdown,
    DashboardWidgetId.passportStamps,
    DashboardWidgetId.memoryOfDay,
    DashboardWidgetId.wrapped,
  ]),
  HomePreset.compact => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    HomeSection.dock,
    HomeSection.today,
    HomeSection.upcoming,
    HomeSection.activity,
  ], density: HomeDensity.compact, fronting: FrontingStyle.list,
      sizes: {for (final s in [HomeSection.today, HomeSection.upcoming, HomeSection.activity]) s: HomeSize.compact}),
  HomePreset.school => _preset(id, [
    HomeSection.welcome,
    HomeSection.fronting,
    DashboardWidgetId.schoolToday,
    HomeSection.upcoming,
    HomeSection.today,
    HomeSection.dock,
  ], fronting: FrontingStyle.compact),
  _ => (current ?? migrateLegacyLayout(DashboardWidgetId.defaults)).copyWith(preset: HomePreset.custom),
};

// ──────────────────────────── Dock actions ────────────────────────────

/// Built-in Home dock actions: the older quick actions plus shortcuts to
/// the main areas.
abstract final class HomeAction {
  static const notes = 'new_note';
  static const finance = 'add_transaction';
  static const headmates = 'headmates';
  static const sleep = 'sleep';
  static const school = 'school';
  static const polls = 'polls';
  static const calendar = 'open_calendar';
  static const status = 'set_status';
  static const more = 'more';
  static const care = 'care';

  static const builtIns = [
    QuickActionId.switchFront,
    QuickActionId.logMood,
    QuickActionId.journal,
    notes,
    headmates,
    care,
    finance,
    calendar,
    sleep,
    QuickActionId.cycle,
    school,
    status,
    polls,
    QuickActionId.event,
    QuickActionId.startLocation,
    QuickActionId.clockIn,
    QuickActionId.contact,
    QuickActionId.insights,
    QuickActionId.timeline,
    QuickActionId.dictionary,
    QuickActionId.achievements,
    QuickActionId.importCenter,
    QuickActionId.logBody,
    QuickActionId.birthday,
  ];

  static const defaults = [
    QuickActionId.journal,
    QuickActionId.logMood,
    headmates,
    notes,
    finance,
    calendar,
    sleep,
    QuickActionId.cycle,
    school,
  ];
}

/// Places a custom shortcut may open (routes that always exist).
const homeShortcutTargets = <String, String>{
  'members': '/members',
  'notes': '/notes',
  'journal': '/journal',
  'mood': '/mood',
  'calendar': '/calendar',
  'sleep': '/sleep',
  'cycle': '/cycle',
  'finance': '/finance',
  'school': '/school',
  'polls': '/polls',
  'music': '/music',
  'insights': '/insights',
  'timeline': '/system-timeline',
  'contacts': '/contacts',
  'statuses': '/statuses',
  'settings': '/settings',
};

class HomeShortcut {
  const HomeShortcut({required this.id, required this.label, required this.icon, required this.target});
  final String id;
  final String label;
  final String icon;
  final String target;

  String? get route => homeShortcutTargets[target];

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'icon': icon, 'target': target};

  static HomeShortcut? fromJson(Object? v) {
    if (v is! Map) return null;
    final id = v['id'], label = v['label'], target = v['target'];
    if (id is! String || label is! String || target is! String) return null;
    if (!homeShortcutTargets.containsKey(target)) return null;
    return HomeShortcut(id: id, label: label, icon: v['icon'] as String? ?? 'star', target: target);
  }
}

// ──────────────────────────── Settings ────────────────────────────

/// Activity timeline sources.
abstract final class ActivityKind {
  static const fronting = 'fronting';
  static const mood = 'mood';
  static const journal = 'journal';
  static const notes = 'notes';
  static const sleep = 'sleep';
  static const statuses = 'statuses';
  static const fitness = 'fitness';
  static const achievements = 'achievements';
  static const finance = 'finance';
  static const all = [fronting, mood, journal, notes, sleep, statuses, fitness, achievements, finance];
}

/// Home settings live in one synced record (kind `home.settings`).
class HomeSettings {
  const HomeSettings(this.record);
  final TrackerRecord? record;

  // Same record object → same settings, so Home doesn't rebuild for
  // unrelated tracker writes.
  @override
  bool operator ==(Object other) => other is HomeSettings && identical(other.record, record);

  @override
  int get hashCode => identityHashCode(record);

  Map<String, dynamic> get _f => record?.fields ?? const {};
  bool _b(String k, bool d) => _f[k] is bool ? _f[k] as bool : d;

  /// The saved layout, or null before the first save (the caller migrates
  /// the older dashboard list).
  HomeLayout? get layout => HomeLayout.fromJson(_f['layout']);

  /// The layout used for a new alter layout and by "Restore default".
  HomeLayout? get systemDefault => HomeLayout.fromJson(_f['systemDefault']);

  /// memberId → layout.
  Map<String, HomeLayout> get alterLayouts {
    final v = _f['alterLayouts'];
    if (v is! Map) return const {};
    return {
      for (final e in v.entries)
        if (e.key is String)
          if (HomeLayout.fromJson(e.value) case final l?) e.key as String: l,
    };
  }

  /// Switch to the Primary fronter's own layout when they have one.
  bool get followFronter => _b('followFronter', true);

  List<String>? get dock {
    final v = _f['dock'];
    return v is List ? [for (final x in v) if (x is String) x] : null;
  }

  List<HomeShortcut> get shortcuts {
    final v = _f['shortcuts'];
    return v is List ? [for (final x in v) ?HomeShortcut.fromJson(x)] : const [];
  }

  String get motto => (_f['motto'] as String?) ?? '';
  String? get banner => _f['banner'] as String?;
  bool get showClock => _b('showClock', true);
  bool get showWeather => _b('showWeather', false);
  bool get showGreeting => _b('showGreeting', true);
  bool get hideSensitive => _b('hideSensitive', true);

  Set<String> get activityKinds {
    final v = _f['activityKinds'];
    return v is List
        ? {for (final x in v) if (x is String) x}
        : {...ActivityKind.all}..remove(ActivityKind.finance);
  }

  /// Today at a Glance tiles, in order.
  List<String> get glance {
    final v = _f['glance'];
    return v is List ? [for (final x in v) if (x is String) x] : GlanceTile.defaults;
  }
}

abstract final class GlanceTile {
  static const sleep = 'sleep';
  static const mood = 'mood';
  /// Habits checked off today.
  static const tasks = 'tasks';
  static const cycle = 'cycle';
  static const events = 'events';
  static const all = [sleep, mood, tasks, cycle, events];
  static const defaults = [sleep, mood, tasks, cycle];
}

final homeSettingsProvider = Provider<HomeSettings>((ref) {
  final list = ref.watch(trackerKindProvider(TrackerKind.homeSettings)).value ?? const <TrackerRecord>[];
  return HomeSettings(list.isEmpty ? null : list.first);
});

/// The layout Home draws now: the Primary fronter's own layout when they
/// have one and following is on, else the system layout (migrated from the
/// older dashboard list on first run).
final effectiveHomeLayoutProvider = Provider<HomeLayout>((ref) {
  final s = ref.watch(homeSettingsProvider);
  if (s.followFronter) {
    final primary = ref.watch(primaryFronterIdProvider);
    final own = primary == null ? null : s.alterLayouts[primary];
    if (own != null) return own;
  }
  return s.layout ?? migrateLegacyLayout(ref.watch(legacyDashboardIdsProvider));
});

/// Whose layout is in effect: a member id, or null for the system layout.
final homeLayoutOwnerProvider = Provider<String?>((ref) {
  final s = ref.watch(homeSettingsProvider);
  if (!s.followFronter) return null;
  final primary = ref.watch(primaryFronterIdProvider);
  return primary != null && s.alterLayouts.containsKey(primary) ? primary : null;
});

/// The older dashboard card list (Home Studio keeps it in step so the
/// visible cards survive a downgrade).
final legacyDashboardIdsProvider = Provider<List<String>>(
  (ref) => ref.watch(dashboardWidgetsProvider).value ?? DashboardWidgetId.defaults,
);

/// Writes [changes] into the Home settings record, creating it on first use.
Future<void> updateHomeSettings(WidgetRef ref, Map<String, Object?> changes) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final rec = ref.read(homeSettingsProvider).record;
  if (rec == null) {
    await n.create(kind: TrackerKind.homeSettings, title: 'Home settings', fields: changes);
  } else {
    await n.save(rec.withFields(changes));
  }
}

/// Saves [layout] for [owner] (a member id), or as the system layout.
Future<void> saveHomeLayout(WidgetRef ref, HomeLayout layout, {String? owner}) {
  if (owner == null) return updateHomeSettings(ref, {'layout': layout.toJson()});
  final all = {
    for (final e in ref.read(homeSettingsProvider).alterLayouts.entries) e.key: e.value.toJson(),
    owner: layout.toJson(),
  };
  return updateHomeSettings(ref, {'alterLayouts': all});
}

Future<void> removeAlterLayout(WidgetRef ref, String owner) {
  final all = {
    for (final e in ref.read(homeSettingsProvider).alterLayouts.entries)
      if (e.key != owner) e.key: e.value.toJson(),
  };
  return updateHomeSettings(ref, {'alterLayouts': all});
}

/// A shareable copy of a layout (no personal data: section ids and sizes).
String exportHomeLayout(HomeLayout l) =>
    const JsonEncoder.withIndent('  ').convert({'prismHomeLayout': l.toJson()});

/// Reads a layout exported by [exportHomeLayout]. Null when it isn't one.
HomeLayout? importHomeLayout(String text) {
  try {
    final v = jsonDecode(text);
    if (v is Map && v['prismHomeLayout'] != null) return HomeLayout.fromJson(v['prismHomeLayout']);
    return HomeLayout.fromJson(v);
  } catch (_) {
    return null;
  }
}
