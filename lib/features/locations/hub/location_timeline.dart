import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_widgets.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/locations/views/location_session_sheet.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/live_ticker.dart';

// ───────────────────────── Linked records ─────────────────────────

/// What else Prism recorded during a visit. Purely by time overlap: it
/// never infers who was fronting or how anyone felt.
class VisitLinks {
  const VisitLinks({
    this.frontingCount = 0,
    this.fronters = const {},
    this.journal = 0,
    this.mood = 0,
  });
  final int frontingCount;
  final Set<String> fronters;
  final int journal;
  final int mood;
  bool get isEmpty => frontingCount == 0 && journal == 0 && mood == 0;
}

final visitLinksProvider = Provider<Map<String, VisitLinks>>((ref) {
  final visits = ref.watch(locationSessionsProvider).value ?? const [];
  if (visits.isEmpty) return const {};
  final fronting = ref.watch(frontingHistoryProvider(600)).value ?? const [];
  final journal =
      ref.watch(trackerKindProvider(TrackerKind.journalEntry)).value ??
      const <TrackerRecord>[];
  final moods = ref.watch(moodEntriesProvider).value ?? const [];
  final now = DateTime.now();
  final out = <String, VisitLinks>{};
  for (final v in visits.take(400)) {
    final start = v.startedAt;
    final end = v.endedAt ?? now;
    var fc = 0;
    final who = <String>{};
    for (final f in fronting) {
      final fe = f.endTime ?? now;
      if (f.startTime.isBefore(end) && fe.isAfter(start)) {
        fc++;
        if (f.memberId != null) who.add(f.memberId!);
      }
    }
    bool inside(DateTime t) => !t.isBefore(start) && !t.isAfter(end);
    final jc = journal.where((j) => inside(j.occurredAt ?? j.createdAt)).length;
    final mc = moods.where((m) => inside(m.recordedAt)).length;
    out[v.id] = VisitLinks(
      frontingCount: fc,
      fronters: who,
      journal: jc,
      mood: mc,
    );
  }
  return out;
});

String locMemberName(WidgetRef ref, Member m) => m.effectiveName(
  preferDisplayName: ref.watch(memberNamePreferDisplayProvider),
);

// ───────────────────────── Timeline ─────────────────────────

class LocationTimelineView extends ConsumerStatefulWidget {
  const LocationTimelineView({super.key, this.placeId, this.embedded = false});

  /// Only this place's visits (used on the place profile).
  final String? placeId;

  /// Embedded in another scroll view: renders a column, not a list.
  final bool embedded;

  @override
  ConsumerState<LocationTimelineView> createState() =>
      _LocationTimelineViewState();
}

class _LocationTimelineViewState extends ConsumerState<LocationTimelineView> {
  bool _calendar = false;
  String? _headmate;
  bool _bookmarked = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = ref.watch(locationSessionsProvider).value ?? const [];
    final metas = ref.watch(visitMetaMapProvider);
    final links = ref.watch(visitLinksProvider);
    final members =
        ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];

    var visits = all
        .where((s) => widget.placeId == null || s.locationId == widget.placeId)
        .toList();
    if (_bookmarked) {
      visits = visits.where((s) => metas[s.id]?.bookmarked ?? false).toList();
    }
    if (_headmate != null) {
      visits = visits
          .where(
            (s) =>
                (metas[s.id]?.headmates.contains(_headmate) ?? false) ||
                (links[s.id]?.fronters.contains(_headmate) ?? false),
          )
          .toList();
    }
    final dups = ref
        .read(locationHubActionsProvider)
        .duplicates(widget.placeId == null ? all : visits);

    final controls = <Widget>[
      Row(
        children: [
          Expanded(
            child: PrismSegmentedControl<bool>(
              segments: [
                PrismSegment(
                  value: false,
                  label: tr(context, 'Timeline', 'Cronología'),
                ),
                PrismSegment(
                  value: true,
                  label: tr(context, 'Calendar', 'Calendario'),
                ),
              ],
              selected: _calendar,
              onChanged: (v) => setState(() => _calendar = v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            PrismChip(
              label: tr(context, '🔖 Bookmarked', '🔖 Guardadas'),
              selected: _bookmarked,
              onTap: () => setState(() => _bookmarked = !_bookmarked),
            ),
            const SizedBox(width: 6),
            PrismChip(
              label: tr(context, 'Everyone', 'Todos'),
              selected: _headmate == null,
              onTap: () => setState(() => _headmate = null),
            ),
            for (final m in members) ...[
              const SizedBox(width: 6),
              PrismChip(
                label: '${m.emoji} ${locMemberName(ref, m)}'.trim(),
                selected: _headmate == m.id,
                onTap: () =>
                    setState(() => _headmate = _headmate == m.id ? null : m.id),
              ),
            ],
          ],
        ),
      ),
      if (_headmate != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(
            tr(
              context,
              'Visits linked to them by hand, or overlapping their fronting records.',
              'Visitas vinculadas a mano o que coinciden con sus registros de frente.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      if (dups.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: PrismSurface(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(PhosphorIcons.copy(), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(
                      context,
                      '${dups.length} visit${dups.length == 1 ? '' : 's'} look like duplicates (same place, minutes apart).',
                      '${dups.length} visita${dups.length == 1 ? '' : 's'} parecen duplicadas (mismo lugar, minutos de diferencia).',
                    ),
                  ),
                ),
                PrismButton(
                  label: tr(context, 'Merge', 'Fusionar'),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final hub = ref.read(locationHubActionsProvider);
                    for (final (a, b) in dups) {
                      await hub.mergeVisits(a, b);
                    }
                    if (context.mounted) {
                      PrismToast.show(
                        context,
                        message: tr(context, 'Merged', 'Fusionadas'),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
    ];

    final body = _calendar
        ? _calendarView(context, visits)
        : _timeline(context, visits);

    final children = [...controls, ...body];
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: children,
    );
  }

  List<Widget> _timeline(BuildContext context, List<LocationSession> visits) {
    final theme = Theme.of(context);
    if (visits.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            tr(context, 'No visits to show yet.', 'Aún no hay visitas.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ];
    }
    final shown = visits.take(widget.embedded ? 20 : 300).toList();
    final days = groupBy(
      shown,
      (LocationSession s) =>
          DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day),
    );
    final fmt = DateFormat.yMMMEd(Localizations.localeOf(context).toString());
    return [
      for (final d in days.entries) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Text(
            '${relativeDay(context, d.key)} · ${fmt.format(d.key)}',
            style: theme.textTheme.labelLarge,
          ),
        ),
        for (var i = 0; i < d.value.length; i++) ...[
          VisitTile(session: d.value[i]),
          if (i + 1 < d.value.length) _gap(context, d.value[i + 1], d.value[i]),
        ],
      ],
    ];
  }

  /// The time between two visits on the same day ("In transit").
  Widget _gap(
    BuildContext context,
    LocationSession earlier,
    LocationSession later,
  ) {
    final end = earlier.endedAt;
    if (end == null) return const SizedBox(height: 4);
    final gap = later.startedAt.difference(end);
    if (gap.inMinutes < 2) return const SizedBox(height: 4);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 0, 0),
      child: Row(
        children: [
          Container(
            width: 2,
            height: 26,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
          ),
          const SizedBox(width: 12),
          Icon(
            PhosphorIcons.path(),
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            tr(
              context,
              'Between places · ${shortDuration(gap)}',
              'Entre lugares · ${shortDuration(gap)}',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _calendarView(
    BuildContext context,
    List<LocationSession> visits,
  ) {
    final theme = Theme.of(context);
    final places = {
      for (final p
          in ref.watch(savedLocationsProvider).value ?? const <SavedLocation>[])
        p.id: p,
    };
    final metas = ref.watch(placeMetaMapProvider);
    final byDay = groupBy(
      visits,
      (LocationSession s) =>
          DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day),
    );
    final first = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = (first.weekday + 6) % 7; // Monday first
    final locale = Localizations.localeOf(context).toString();
    final selected = _day;
    return [
      Row(
        children: [
          PrismIconButton(
            icon: PhosphorIcons.caretLeft(),
            tooltip: tr(context, 'Previous month', 'Mes anterior'),
            onPressed: () => setState(
              () => _month = DateTime(_month.year, _month.month - 1),
            ),
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM(locale).format(_month),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
          ),
          PrismIconButton(
            icon: PhosphorIcons.caretRight(),
            tooltip: tr(context, 'Next month', 'Mes siguiente'),
            onPressed: () => setState(
              () => _month = DateTime(_month.year, _month.month + 1),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 0.9,
        children: [
          for (var i = 0; i < lead; i++) const SizedBox.shrink(),
          for (var d = 1; d <= daysInMonth; d++)
            Builder(
              builder: (context) {
                final day = DateTime(_month.year, _month.month, d);
                final list = byDay[day] ?? const <LocationSession>[];
                final isSel = selected == day;
                final colors = {
                  for (final s in list)
                    placeAccent(
                      context,
                      places[s.locationId],
                      metas[s.locationId],
                    ),
                }.take(4).toList();
                return InkWell(
                  borderRadius: prismCorners(context, 10),
                  onTap: () => setState(() => _day = isSel ? null : day),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isSel
                          ? theme.colorScheme.primary.withValues(alpha: 0.18)
                          : null,
                      borderRadius: prismCorners(context, 10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('$d', style: theme.textTheme.bodyMedium),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final c in colors)
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      if (selected != null) ...[
        const SizedBox(height: 8),
        Text(
          DateFormat.yMMMEd(locale).format(selected),
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        if ((byDay[selected] ?? const []).isEmpty)
          Text(
            tr(context, 'No visits on this day.', 'Sin visitas este día.'),
            style: theme.textTheme.bodySmall,
          ),
        for (final s in byDay[selected] ?? const <LocationSession>[])
          VisitTile(session: s),
      ],
    ];
  }
}

/// One visit in the timeline.
class VisitTile extends ConsumerWidget {
  const VisitTile({super.key, required this.session});
  final LocationSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final places = ref.watch(savedLocationsProvider).value ?? const [];
    final place = places.firstWhereOrNull((p) => p.id == session.locationId);
    final meta = ref.watch(placeMetaProvider(session.locationId));
    final visit = ref.watch(visitMetaProvider(session.id));
    final links = ref.watch(visitLinksProvider)[session.id];
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final time = context.mounted ? MaterialLocalizations.of(context) : null;
    String hm(DateTime t) =>
        time?.formatTimeOfDay(TimeOfDay.fromDateTime(t)) ?? '';
    return PrismSurface(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(12),
      accentColor: session.isActive ? placeAccent(context, place, meta) : null,
      onTap: () => showVisitDetail(context, session.id),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlaceGlyph(place: place, meta: meta, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        place?.name ??
                            tr(context, 'Deleted place', 'Lugar eliminado'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (visit.bookmarked)
                      Icon(
                        PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill),
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                LiveTicker(
                  builder: (context, now) => Text(
                    session.isActive
                        ? tr(
                            context,
                            'Since ${hm(session.startedAt)} · ${shortDuration(session.durationAt(now))} so far',
                            'Desde ${hm(session.startedAt)} · ${shortDuration(session.durationAt(now))} hasta ahora',
                          )
                        : '${hm(session.startedAt)} – ${hm(session.endedAt!)} · ${shortDuration(session.durationAt(now))}',
                    style: muted?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (session.isActive)
                      _MiniTag(tr(context, '● Now', '● Ahora')),
                    if (visit.isAuto)
                      _MiniTag(tr(context, 'Auto-detected', 'Detectada')),
                    if (visit.source == 'edited')
                      _MiniTag(tr(context, 'Corrected', 'Corregida')),
                    if ((links?.frontingCount ?? 0) > 0)
                      _MiniTag(
                        tr(
                          context,
                          '${links!.frontingCount} fronting',
                          '${links.frontingCount} de frente',
                        ),
                      ),
                    if ((links?.journal ?? 0) > 0)
                      _MiniTag(
                        tr(
                          context,
                          '${links!.journal} journal',
                          '${links.journal} diario',
                        ),
                      ),
                    if ((links?.mood ?? 0) > 0)
                      _MiniTag(
                        tr(
                          context,
                          '${links!.mood} mood',
                          '${links.mood} ánimo',
                        ),
                      ),
                    if (visit.headmates.isNotEmpty)
                      _MiniTag('👥 ${visit.headmates.length}'),
                  ],
                ),
                if (session.note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    session.note!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
        borderRadius: prismRound(context),
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }
}

// ───────────────────────── Visit detail ─────────────────────────

Future<void> showVisitDetail(BuildContext context, String sessionId) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (context, scroll) =>
          _VisitDetail(sessionId: sessionId, scroll: scroll),
    );

class _VisitDetail extends ConsumerStatefulWidget {
  const _VisitDetail({required this.sessionId, required this.scroll});
  final String sessionId;
  final ScrollController scroll;
  @override
  ConsumerState<_VisitDetail> createState() => _VisitDetailState();
}

class _VisitDetailState extends ConsumerState<_VisitDetail> {
  late final _note = TextEditingController();
  late final _private = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _note.dispose();
    _private.dispose();
    super.dispose();
  }

  LocationHubActions get _hub => ref.read(locationHubActionsProvider);

  Future<void> _saveNotes(LocationSession s) async {
    final note = _note.text.trim();
    if (note != (s.note ?? '')) {
      await ref
          .read(locationsNotifierProvider.notifier)
          .saveSession(s.copyWith(note: note.isEmpty ? null : note));
    }
    final priv = _private.text.trim();
    final visit = ref.read(visitMetaProvider(s.id));
    if (priv != (visit.privateNote ?? '')) {
      await _hub.saveVisit(s.id, {
        'private': priv.isEmpty ? null : priv,
      }, at: s.startedAt);
    }
  }

  Future<void> _split(LocationSession s) async {
    final end = s.endedAt ?? DateTime.now();
    final mid = s.startedAt.add(end.difference(s.startedAt) ~/ 2);
    final t = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(mid),
    );
    if (t == null || !mounted) return;
    var at = DateTime(
      s.startedAt.year,
      s.startedAt.month,
      s.startedAt.day,
      t.hour,
      t.minute,
    );
    if (at.isBefore(s.startedAt)) at = at.add(const Duration(days: 1));
    if (!at.isAfter(s.startedAt) || !at.isBefore(end)) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Pick a time inside this visit.',
          'Elige una hora dentro de esta visita.',
        ),
      );
      return;
    }
    await _hub.splitVisit(s, at);
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Split into two visits',
          'Dividida en dos visitas',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessions = ref.watch(locationSessionsProvider).value ?? const [];
    final s = sessions.firstWhereOrNull((x) => x.id == widget.sessionId);
    if (s == null) {
      return SafeArea(
        child: Column(
          children: [
            PrismSheetTopBar(title: tr(context, 'Visit', 'Visita')),
            Expanded(
              child: Center(
                child: Text(
                  tr(
                    context,
                    'This visit was removed.',
                    'Esta visita se eliminó.',
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final places = ref.watch(savedLocationsProvider).value ?? const [];
    final place = places.firstWhereOrNull((p) => p.id == s.locationId);
    final meta = ref.watch(placeMetaProvider(s.locationId));
    final visit = ref.watch(visitMetaProvider(s.id));
    final links = ref.watch(visitLinksProvider)[s.id] ?? const VisitLinks();
    final members =
        ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];
    final byId = {for (final m in members) m.id: m};
    if (!_loaded) {
      _loaded = true;
      _note.text = s.note ?? '';
      _private.text = visit.privateNote ?? '';
    }
    // Neighbours at the same place, for merging.
    final sorted = [...sessions]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final i = sorted.indexWhere((x) => x.id == s.id);
    final prev = i > 0 ? sorted[i - 1] : null;
    final next = i >= 0 && i + 1 < sorted.length ? sorted[i + 1] : null;
    final loc = MaterialLocalizations.of(context);
    String when(DateTime t) =>
        '${DateFormat.MMMd(Localizations.localeOf(context).toString()).format(t)} '
        '${loc.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: place?.name ?? tr(context, 'Visit', 'Visita'),
            trailing: PrismIconButton(
              icon: visit.bookmarked
                  ? PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill)
                  : PhosphorIcons.bookmarkSimple(),
              tooltip: tr(context, 'Bookmark', 'Guardar'),
              onPressed: () => _hub.saveVisit(s.id, {
                'bookmark': visit.bookmarked ? null : true,
              }, at: s.startedAt),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              children: [
                PrismSurface(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      PlaceGlyph(place: place, meta: meta),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${when(s.startedAt)} → ${s.endedAt == null ? tr(context, 'now', 'ahora') : when(s.endedAt!)}',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 2),
                            LiveTicker(
                              builder: (context, now) => Text(
                                shortDuration(s.durationAt(now)),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              switch (visit.source) {
                                'auto' => tr(
                                  context,
                                  'Detected automatically${visit.accuracy == null ? '' : ' · ±${visit.accuracy!.round()} m'}',
                                  'Detectada automáticamente${visit.accuracy == null ? '' : ' · ±${visit.accuracy!.round()} m'}',
                                ),
                                'edited' => tr(
                                  context,
                                  'Corrected by hand',
                                  'Corregida a mano',
                                ),
                                _ => tr(
                                  context,
                                  'Logged by hand',
                                  'Registrada a mano',
                                ),
                              },
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      label: tr(context, 'Edit times', 'Editar horas'),
                      icon: PhosphorIcons.clock(),
                      density: PrismControlDensity.compact,
                      onPressed: () async {
                        await showLocationSessionSheet(context, editing: s);
                        if (visit.isAuto) {
                          await _hub.saveVisit(s.id, {'source': 'edited'});
                        }
                      },
                    ),
                    PrismButton(
                      label: tr(context, 'Split', 'Dividir'),
                      icon: PhosphorIcons.scissors(),
                      density: PrismControlDensity.compact,
                      onPressed: () => _split(s),
                    ),
                    if (s.isActive)
                      PrismButton(
                        label: tr(context, 'End visit now', 'Terminar ahora'),
                        icon: PhosphorIcons.stop(),
                        density: PrismControlDensity.compact,
                        onPressed: () => ref
                            .read(locationsNotifierProvider.notifier)
                            .stopSession(),
                      ),
                    if (prev != null && prev.locationId == s.locationId)
                      PrismButton(
                        label: tr(
                          context,
                          'Merge with previous',
                          'Unir con la anterior',
                        ),
                        icon: PhosphorIcons.arrowsInLineVertical(),
                        density: PrismControlDensity.compact,
                        onPressed: () => _hub.mergeVisits(prev, s),
                      ),
                    if (next != null && next.locationId == s.locationId)
                      PrismButton(
                        label: tr(
                          context,
                          'Merge with next',
                          'Unir con la siguiente',
                        ),
                        icon: PhosphorIcons.arrowsInLineVertical(),
                        density: PrismControlDensity.compact,
                        onPressed: () => _hub.mergeVisits(s, next),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  tr(context, 'Notes', 'Notas'),
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Focus(
                  onFocusChange: (f) {
                    if (!f) _saveNotes(s);
                  },
                  child: PrismTextField(
                    controller: _note,
                    hintText: tr(
                      context,
                      'What happened here?',
                      '¿Qué pasó aquí?',
                    ),
                    minLines: 2,
                    maxLines: 5,
                  ),
                ),
                const SizedBox(height: 10),
                Focus(
                  onFocusChange: (f) {
                    if (!f) _saveNotes(s);
                  },
                  child: PrismTextField(
                    controller: _private,
                    labelText: tr(
                      context,
                      '🔒 Private note',
                      '🔒 Nota privada',
                    ),
                    helperText: tr(
                      context,
                      'Kept out of exports and shared views.',
                      'Queda fuera de exportaciones y vistas compartidas.',
                    ),
                    minLines: 1,
                    maxLines: 4,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  tr(context, 'Headmates here', 'Headmates aquí'),
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  tr(
                    context,
                    'Optional — only who you add. Prism never guesses switches from places.',
                    'Opcional: solo quien añadas. Prism nunca deduce cambios por lugares.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in members)
                      PrismChip(
                        label: '${m.emoji} ${locMemberName(ref, m)}'.trim(),
                        selected: visit.headmates.contains(m.id),
                        onTap: () {
                          final set = {...visit.headmates};
                          set.contains(m.id) ? set.remove(m.id) : set.add(m.id);
                          _hub.saveVisit(s.id, {
                            'headmates': set.isEmpty ? null : set.toList(),
                          }, at: s.startedAt);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  tr(context, 'During this visit', 'Durante esta visita'),
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                PrismSurface(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        links.frontingCount == 0
                            ? tr(
                                context,
                                'No fronting records overlap.',
                                'Ningún registro de frente coincide.',
                              )
                            : tr(
                                context,
                                '${links.frontingCount} fronting record${links.frontingCount == 1 ? '' : 's'}: ${links.fronters.map((id) => byId[id] == null ? '?' : locMemberName(ref, byId[id]!)).join(', ')}',
                                '${links.frontingCount} registro${links.frontingCount == 1 ? '' : 's'} de frente: ${links.fronters.map((id) => byId[id] == null ? '?' : locMemberName(ref, byId[id]!)).join(', ')}',
                              ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          '${links.journal} journal entr${links.journal == 1 ? 'y' : 'ies'} · ${links.mood} mood check-in${links.mood == 1 ? '' : 's'}',
                          '${links.journal} entrada${links.journal == 1 ? '' : 's'} de diario · ${links.mood} registro${links.mood == 1 ? '' : 's'} de ánimo',
                        ),
                      ),
                      const SizedBox(height: 8),
                      PrismButton(
                        label: tr(
                          context,
                          'Write a journal entry',
                          'Escribir en el diario',
                        ),
                        icon: PhosphorIcons.notebook(),
                        density: PrismControlDensity.compact,
                        onPressed: () => showJournalEditor(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                PrismButton(
                  label: tr(context, 'Delete visit', 'Eliminar visita'),
                  tone: PrismButtonTone.destructive,
                  icon: PhosphorIcons.trash(),
                  onPressed: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(
                        context,
                        'Delete this visit?',
                        '¿Eliminar esta visita?',
                      ),
                      message: tr(
                        context,
                        'It’s removed from your history on every synced device.',
                        'Se elimina de tu historial en todos los dispositivos.',
                      ),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (!ok) return;
                    await _hub.deleteVisit(s.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
