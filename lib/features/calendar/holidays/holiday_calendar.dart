import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/features/calendar/holidays/world_holidays.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/prism_shapes.dart';
import 'package:prism_plurality/shared/widgets/prism_chip.dart';
import 'package:prism_plurality/shared/widgets/prism_switch_row.dart';

/// Which holidays the Calendar shows. On by default, everything included.
@immutable
class HolidaySettings {
  const HolidaySettings({this.enabled = true, this.hiddenKinds = const {}, this.hiddenRegions = const {}});

  final bool enabled;
  final Set<HolidayKind> hiddenKinds;
  final Set<HolidayRegion> hiddenRegions;

  bool shows(WorldHoliday h) => enabled && !hiddenKinds.contains(h.kind) && !hiddenRegions.contains(h.region);

  HolidaySettings copyWith({bool? enabled, Set<HolidayKind>? hiddenKinds, Set<HolidayRegion>? hiddenRegions}) => HolidaySettings(
    enabled: enabled ?? this.enabled,
    hiddenKinds: hiddenKinds ?? this.hiddenKinds,
    hiddenRegions: hiddenRegions ?? this.hiddenRegions,
  );

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'hiddenKinds': [for (final k in hiddenKinds) k.name],
    'hiddenRegions': [for (final r in hiddenRegions) r.name],
  };

  factory HolidaySettings.fromJson(Map<String, Object?> j) => HolidaySettings(
    enabled: j['enabled'] as bool? ?? true,
    hiddenKinds: {
      for (final n in (j['hiddenKinds'] as List? ?? const []))
        ...HolidayKind.values.where((k) => k.name == n),
    },
    hiddenRegions: {
      for (final n in (j['hiddenRegions'] as List? ?? const []))
        ...HolidayRegion.values.where((r) => r.name == n),
    },
  );
}

class HolidaySettingsNotifier extends Notifier<HolidaySettings> {
  static const _key = 'calendar_holidays_v1';

  @override
  HolidaySettings build() {
    _load();
    return const HolidaySettings();
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return;
      state = HolidaySettings.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {}
  }

  Future<void> set(HolidaySettings s) async {
    state = s;
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(s.toJson()));
    } catch (_) {}
  }
}

final holidaySettingsProvider = NotifierProvider<HolidaySettingsNotifier, HolidaySettings>(HolidaySettingsNotifier.new);

/// The holidays the Calendar shows on [day].
List<WorldHoliday> shownHolidaysOn(HolidaySettings s, DateTime day) =>
    s.enabled ? [for (final h in worldHolidaysOn(day)) if (s.shows(h)) h] : const [];

/// The first holiday's emoji, in a month cell.
class HolidayDayGlyph extends ConsumerWidget {
  const HolidayDayGlyph({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = shownHolidaysOn(ref.watch(holidaySettingsProvider), day);
    if (list.isEmpty) return const SizedBox.shrink();
    return Tooltip(
      message: list.map((h) => h.name).join('\n'),
      child: Padding(
        padding: const EdgeInsets.only(right: 2),
        child: Text(list.first.emoji, style: const TextStyle(fontSize: 9)),
      ),
    );
  }
}

/// The day's holidays, in the Calendar's day panel and day view.
class CalendarHolidaysForDay extends ConsumerWidget {
  const CalendarHolidaysForDay({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = shownHolidaysOn(ref.watch(holidaySettingsProvider), day);
    if (list.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final h in list)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.tertiaryContainer.withValues(alpha: 0.45),
              borderRadius: prismCorners(context, 10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 26, child: Text(h.emoji, style: const TextStyle(fontSize: 18))),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        [
                          h.where,
                          es ? h.kind.es : h.kind.en,
                          if (h.note != null) h.note!,
                          if (h.approximate && h.note == null)
                            tr(context, 'date may differ by a day where you live', 'la fecha puede variar un día según el lugar'),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The holiday controls in the Calendar's "Show" sheet.
class HolidayFilterSection extends ConsumerWidget {
  const HolidayFilterSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(holidaySettingsProvider);
    final n = ref.read(holidaySettingsProvider.notifier);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final theme = Theme.of(context);
    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Text(t, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSwitchRow(
          title: tr(context, 'Show holidays', 'Mostrar festivos'),
          subtitle: tr(context, 'Public, religious and cultural days from around the world', 'Días festivos, religiosos y culturales de todo el mundo'),
          icon: Icons.celebration_outlined,
          value: s.enabled,
          onChanged: (v) => n.set(s.copyWith(enabled: v)),
        ),
        if (s.enabled) ...[
          label(tr(context, 'Kinds', 'Tipos')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in HolidayKind.values)
                  PrismChip(
                    label: '${k.emoji} ${es ? k.es : k.en}',
                    selected: !s.hiddenKinds.contains(k),
                    onTap: () => n.set(s.copyWith(
                      hiddenKinds: s.hiddenKinds.contains(k) ? ({...s.hiddenKinds}..remove(k)) : {...s.hiddenKinds, k},
                    )),
                  ),
              ],
            ),
          ),
          label(tr(context, 'Regions', 'Regiones')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in HolidayRegion.values)
                  PrismChip(
                    label: es ? r.es : r.en,
                    selected: !s.hiddenRegions.contains(r),
                    onTap: () => n.set(s.copyWith(
                      hiddenRegions: s.hiddenRegions.contains(r) ? ({...s.hiddenRegions}..remove(r)) : {...s.hiddenRegions, r},
                    )),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
