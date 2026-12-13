import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:collection/collection.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/habit.dart';
import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/features/cozy/views/comfort_view.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/journal/views/journal_editor_sheet.dart';
import 'package:prism_plurality/features/locations/hub/location_map.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_settings_view.dart';
import 'package:prism_plurality/features/locations/hub/location_timeline.dart';
import 'package:prism_plurality/features/locations/hub/location_tracking.dart';
import 'package:prism_plurality/features/locations/hub/location_widgets.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/locations/views/location_editor_sheet.dart';
import 'package:prism_plurality/features/locations/views/location_session_sheet.dart';
import 'package:prism_plurality/features/mood/views/log_mood_sheet.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/live_ticker.dart';

enum LocationsTab { overview, places, timeline, map, settings }

void openPlace(BuildContext context, String id) {
  if (id.isEmpty) return;
  context.push(AppRoutePaths.locationPlace(id));
}

/// The Locations journal: where you are, your saved places, the visit
/// timeline, the map and the (opt-in) automatic logging settings.
class LocationsScreen extends ConsumerStatefulWidget {
  const LocationsScreen({super.key, this.showBackButton = false});
  final bool showBackButton;
  @override
  ConsumerState<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends ConsumerState<LocationsScreen> {
  LocationsTab _tab = LocationsTab.overview;

  @override
  Widget build(BuildContext context) {
    final locationsAsync = ref.watch(savedLocationsProvider);
    final sessionsAsync = ref.watch(locationSessionsProvider);
    final error = locationsAsync.error ?? sessionsAsync.error;
    final ready = locationsAsync.hasValue && sessionsAsync.hasValue;
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Locations', 'Lugares'),
        showBackButton: widget.showBackButton,
        actions: [
          const FeatureDataAction(featureId: 'locations'),
          PrismTopBarAction(
            icon: AppIcons.add,
            tooltip: tr(context, 'Save a place', 'Guardar un lugar'),
            onPressed: () => showLocationEditor(context),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _tab,
        child: error != null
          ? Center(child: Text('$error'))
          : !ready
          ? const PrismLoadingState()
          : ClampedBody(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: PrismSegmentedControl<LocationsTab>(
                      segments: [
                        PrismSegment(
                          value: LocationsTab.overview,
                          label: tr(context, 'Overview', 'Resumen'),
                        ),
                        PrismSegment(
                          value: LocationsTab.places,
                          label: tr(context, 'Places', 'Lugares'),
                        ),
                        PrismSegment(
                          value: LocationsTab.timeline,
                          label: tr(context, 'Timeline', 'Visitas'),
                        ),
                        PrismSegment(
                          value: LocationsTab.map,
                          label: tr(context, 'Map', 'Mapa'),
                        ),
                        PrismSegment(
                          value: LocationsTab.settings,
                          label: tr(context, 'Settings', 'Ajustes'),
                        ),
                      ],
                      selected: _tab,
                      onChanged: (t) => setState(() => _tab = t),
                    ),
                  ),
                  Expanded(
                    child: SectionSwitcher(
 id: _tab,
 child: switch (_tab) {
                      LocationsTab.overview => _Overview(
                        onTab: (t) => setState(() => _tab = t),
                      ),
                      LocationsTab.places => const _PlacesTab(),
                      LocationsTab.timeline => const LocationTimelineView(),
                      LocationsTab.map => LocationMapTab(
                        onOpenPlace: (id) => openPlace(context, id),
                      ),
                      LocationsTab.settings => const LocationSettingsView(),
                    },
),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

// ───────────────────────── Overview ─────────────────────────

class _Overview extends ConsumerWidget {
  const _Overview({required this.onTab});
  final ValueChanged<LocationsTab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final places = ref.watch(sortedSavedLocationsProvider);
    final sessions = ref.watch(locationSessionsProvider).value ?? const [];
    final active = ref.watch(activeLocationSessionProvider);
    final byId = {for (final p in places) p.id: p};
    final moment = ref.watch(locationMomentProvider);
    final pending = ref.watch(pendingVisitsProvider);
    final mapped = ref
        .watch(placeMetaMapProvider)
        .values
        .any((m) => m.hasCoords && byId.containsKey(m.placeId));

    if (places.isEmpty && sessions.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 24, 16, 24 + NavBarInset.of(context)),
        children: [
          EmptyState(
            icon: Icon(AppIcons.navLocations),
            title: tr(context, 'Your location journal', 'Tu diario de lugares'),
            subtitle: tr(
              context,
              'Save places like home, school or a comfort spot, then log visits by hand — or switch on automatic logging in Settings.',
              'Guarda lugares como casa, escuela o un rincón tranquilo y registra visitas a mano, o activa el registro automático en Ajustes.',
            ),
            actionLabel: tr(context, 'Save a place', 'Guardar un lugar'),
            onAction: () => showLocationEditor(context),
          ),
        ],
      );
    }

    final recent = sessions.take(5).toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: [
        _CurrentLocationCard(
          session: active,
          place: active == null ? null : byId[active.locationId],
        ),
        if (moment != null && byId[moment.placeId] != null) ...[
          const SizedBox(height: 10),
          LocationMomentCard(moment: moment, place: byId[moment.placeId]!),
        ],
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 10),
          _PendingCard(pending: pending, places: byId),
        ],
        const SizedBox(height: 12),
        _QuickActions(onTab: onTab),
        if (mapped) ...[
          const SizedBox(height: 12),
          LocationMapView(
            height: 160,
            interactive: false,
            onOpenPlace: (_) => onTab(LocationsTab.map),
          ),
        ],
        LocSectionHeader(
          tr(context, 'Saved places', 'Lugares guardados'),
          action: tr(context, 'See all', 'Ver todo'),
          onAction: () => onTab(LocationsTab.places),
        ),
        if (places.isEmpty)
          Text(
            tr(context, 'No places yet.', 'Aún no hay lugares.'),
            style: theme.textTheme.bodyMedium,
          ),
        for (final p in places.take(4))
          PlaceCard(
            place: p,
            isActive: active?.locationId == p.id,
            onTap: () => openPlace(context, p.id),
          ),
        LocSectionHeader(
          tr(context, 'Recent visits', 'Visitas recientes'),
          action: tr(context, 'Timeline', 'Visitas'),
          onAction: () => onTab(LocationsTab.timeline),
        ),
        if (recent.isEmpty)
          Text(
            tr(context, 'No visits yet.', 'Aún no hay visitas.'),
            style: theme.textTheme.bodyMedium,
          ),
        for (final s in recent) VisitTile(session: s),
      ],
    );
  }
}

/// "Where you are": the saved place, arrival time, duration so far and how
/// the visit was recorded.
class _CurrentLocationCard extends ConsumerStatefulWidget {
  const _CurrentLocationCard({required this.session, required this.place});
  final LocationSession? session;
  final SavedLocation? place;
  @override
  ConsumerState<_CurrentLocationCard> createState() =>
      _CurrentLocationCardState();
}

class _CurrentLocationCardState extends ConsumerState<_CurrentLocationCard> {
  bool _locating = false;

  Future<void> _whereAmI() async {
    setState(() => _locating = true);
    final pos = await currentPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (pos == null) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Location isn’t available. Check it’s on and allowed for Prism.',
          'La ubicación no está disponible. Revisa que esté activada y permitida.',
        ),
      );
      return;
    }
    final places = ref.read(sortedSavedLocationsProvider);
    final metas = ref.read(placeMetaMapProvider);
    (SavedLocation, double)? nearest;
    for (final p in places) {
      final m = metas[p.id];
      if (m == null || !m.hasCoords) continue;
      final d = distanceMetres(pos.latitude, pos.longitude, m.lat!, m.lng!);
      if (nearest == null || d < nearest.$2) nearest = (p, d);
    }
    final inside =
        nearest != null &&
        nearest.$2 <=
            (metas[nearest.$1.id]!.radius + pos.accuracy.clamp(0, 150));
    if (!mounted) return;
    await PrismSheet.show<void>(
      context: context,
      title: inside
          ? tr(
              context,
              'You seem to be at ${nearest.$1.name}',
              'Parece que estás en ${nearest.$1.name}',
            )
          : tr(context, 'Unrecognised location', 'Ubicación no reconocida'),
      subtitle: tr(
        context,
        'GPS accuracy ±${pos.accuracy.round()} m${nearest == null || inside ? '' : ' · nearest saved place: ${nearest.$1.name}, ${nearest.$2 >= 1000 ? '${(nearest.$2 / 1000).toStringAsFixed(1)} km' : '${nearest.$2.round()} m'} away'}',
        'Precisión GPS ±${pos.accuracy.round()} m${nearest == null || inside ? '' : ' · lugar más cercano: ${nearest.$1.name}, a ${nearest.$2 >= 1000 ? '${(nearest.$2 / 1000).toStringAsFixed(1)} km' : '${nearest.$2.round()} m'}'}',
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inside)
              PrismButton(
                label: tr(ctx, 'Start a visit here', 'Empezar una visita aquí'),
                icon: PhosphorIcons.mapPin(),
                tone: PrismButtonTone.filled,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  ref
                      .read(locationsNotifierProvider.notifier)
                      .startSession(nearest!.$1.id);
                },
              ),
            if (!inside) ...[
              PrismButton(
                label: tr(
                  ctx,
                  'Save this spot as a place',
                  'Guardar este punto como lugar',
                ),
                icon: PhosphorIcons.plus(),
                tone: PrismButtonTone.filled,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showLocationEditor(
                    context,
                    lat: pos.latitude,
                    lng: pos.longitude,
                    accuracy: pos.accuracy,
                  );
                },
              ),
              const SizedBox(height: 8),
              PrismButton(
                label: tr(
                  ctx,
                  'Log it at a saved place',
                  'Registrar en un lugar guardado',
                ),
                icon: PhosphorIcons.list(),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showChangeLocation(context, ref);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.session;
    final place = widget.place;
    final meta = place == null ? null : ref.watch(placeMetaProvider(place.id));
    final visit = s == null ? null : ref.watch(visitMetaProvider(s.id));
    final tp = ref.watch(locationPrefsProvider);
    final accent = placeAccent(context, place, meta);
    final now = DateTime.now();
    final loc = MaterialLocalizations.of(context);
    final status = !tp.enabled
        ? tr(
            context,
            'Automatic logging off',
            'Registro automático desactivado',
          )
        : tp.pausedAt(now)
        ? tr(
            context,
            'Paused until ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(tp.pausedUntil!))}',
            'En pausa hasta ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(tp.pausedUntil!))}',
          )
        : !tp.inSchedule(now)
        ? tr(context, 'Outside tracking hours', 'Fuera del horario')
        : tr(context, 'Watching your places', 'Vigilando tus lugares');

    final banner = meta?.banner;
    return PrismSurface(
      tone: PrismSurfaceTone.strong,
      padding: EdgeInsets.zero,
      accentColor: s != null ? accent : null,
      onTap: s == null || place == null
          ? null
          : () => openPlace(context, place.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s != null && banner != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(PrismTokens.radiusMedium),
              ),
              child: SizedBox(height: 96, child: PrismMediaView(id: banner)),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'CURRENT LOCATION', 'UBICACIÓN ACTUAL'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.1,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                if (s == null) ...[
                  Text(
                    tr(context, 'Not at a saved place', 'Fuera de tus lugares'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(
                      context,
                      'Pick a place to start a visit, or check where you are.',
                      'Elige un lugar para empezar una visita o comprueba dónde estás.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      PrismButton(
                        label: tr(context, 'I’m at…', 'Estoy en…'),
                        icon: PhosphorIcons.mapPin(),
                        tone: PrismButtonTone.filled,
                        density: PrismControlDensity.compact,
                        onPressed: () => showChangeLocation(context, ref),
                      ),
                      if (currentPositionSupported)
                        PrismButton(
                          label: tr(context, 'Where am I?', '¿Dónde estoy?'),
                          icon: PhosphorIcons.crosshair(),
                          density: PrismControlDensity.compact,
                          isLoading: _locating,
                          onPressed: _whereAmI,
                        ),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      PlaceGlyph(place: place, meta: meta, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place?.name ??
                                  tr(
                                    context,
                                    'Deleted place',
                                    'Lugar eliminado',
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (meta != null)
                              CategoryChip(categoryId: meta.categoryId),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Fact(
                          label: tr(context, 'Arrived', 'Llegada'),
                          value: loc.formatTimeOfDay(
                            TimeOfDay.fromDateTime(s.startedAt),
                          ),
                        ),
                      ),
                      Expanded(
                        child: LiveTicker(
                          builder: (context, now) => _Fact(
                            label: tr(context, 'Here for', 'Tiempo aquí'),
                            value: shortDuration(s.durationAt(now)),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _Fact(
                          label: tr(context, 'Recorded', 'Registro'),
                          value: visit?.isAuto == true
                              ? tr(context, 'Auto-detected', 'Automático')
                              : visit?.source == 'edited'
                              ? tr(context, 'Corrected', 'Corregido')
                              : tr(context, 'By hand', 'A mano'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      tp.enabled
                          ? PhosphorIcons.broadcast()
                          : PhosphorIcons.handPointing(),
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        status,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (s != null)
                      PrismButton(
                        label: tr(context, 'End visit', 'Terminar'),
                        density: PrismControlDensity.compact,
                        onPressed: () => ref
                            .read(locationsNotifierProvider.notifier)
                            .stopSession(),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Picks a saved place and starts a visit there (ending any current one).
Future<void> showChangeLocation(BuildContext context, WidgetRef ref) async {
  final places = ref.read(sortedSavedLocationsProvider);
  final active = ref.read(activeLocationSessionProvider);
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Where are you?', '¿Dónde estás?'),
    maxHeightFactor: 0.8,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        for (final p in places)
          PrismListRow(
            dense: true,
            leading: PlaceGlyph(
              place: p,
              meta: ref.read(placeMetaProvider(p.id)),
              size: 34,
            ),
            title: Text(p.name),
            selected: active?.locationId == p.id,
            onTap: () {
              Navigator.of(ctx).pop();
              ref.read(locationsNotifierProvider.notifier).startSession(p.id);
            },
          ),
        if (active != null)
          PrismListRow(
            dense: true,
            leading: Icon(PhosphorIcons.mapPinLine()),
            title: Text(
              tr(ctx, 'Not at a saved place', 'Fuera de tus lugares'),
            ),
            onTap: () {
              Navigator.of(ctx).pop();
              ref.read(locationsNotifierProvider.notifier).stopSession();
            },
          ),
        PrismListRow(
          dense: true,
          leading: Icon(PhosphorIcons.plus()),
          title: Text(tr(ctx, 'Somewhere new…', 'Un sitio nuevo…')),
          onTap: () {
            Navigator.of(ctx).pop();
            showLocationEditor(context);
          },
        ),
      ],
    ),
  );
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.onTab});
  final ValueChanged<LocationsTab> onTab;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tp = ref.watch(locationPrefsProvider);
    final paused = tp.pausedAt(DateTime.now());
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        onTap: onTap,
        semanticLabel: label,
        child: Column(
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        action(
          PhosphorIcons.plusCircle(),
          tr(context, 'Log visit', 'Registrar visita'),
          () => showLocationSessionSheet(context),
        ),
        const SizedBox(width: 8),
        action(
          PhosphorIcons.arrowsLeftRight(),
          tr(context, 'Change location', 'Cambiar lugar'),
          () => showChangeLocation(context, ref),
        ),
        const SizedBox(width: 8),
        action(
          !tp.enabled
              ? PhosphorIcons.broadcast()
              : paused
              ? PhosphorIcons.play()
              : PhosphorIcons.pause(),
          !tp.enabled
              ? tr(context, 'Auto-log off', 'Auto: apagado')
              : paused
              ? tr(context, 'Resume tracking', 'Reanudar')
              : tr(context, 'Pause tracking', 'Pausar'),
          () {
            if (!tp.enabled) {
              onTab(LocationsTab.settings);
            } else if (paused) {
              ref.read(locationPrefsProvider.notifier).update({
                'pausedUntil': null,
              });
            } else {
              showPauseTracking(context, ref);
            }
          },
        ),
        const SizedBox(width: 8),
        action(
          PhosphorIcons.bookmarkSimple(),
          tr(context, 'Save place', 'Guardar lugar'),
          () => showLocationEditor(context),
        ),
      ],
    );
  }
}

/// Visits the phone detected that wait for confirmation.
class _PendingCard extends ConsumerWidget {
  const _PendingCard({required this.pending, required this.places});
  final List<PendingVisit> pending;
  final Map<String, SavedLocation> places;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final loc = MaterialLocalizations.of(context);
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              context,
              'Detected visits to review',
              'Visitas detectadas para revisar',
            ),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final v in pending)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${places[v.placeId]?.name ?? tr(context, 'Deleted place', 'Lugar eliminado')} · '
                      '${relativeDay(context, v.start)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(v.start))}'
                      '${v.end == null ? '' : ' – ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(v.end!))}'}',
                    ),
                  ),
                  PrismIconButton(
                    icon: PhosphorIcons.check(),
                    tooltip: tr(context, 'Save visit', 'Guardar visita'),
                    onPressed: () => ref
                        .read(locationTrackingEngineProvider)
                        .confirmPending(v),
                  ),
                  PrismIconButton(
                    icon: PhosphorIcons.x(),
                    tooltip: tr(context, 'Discard', 'Descartar'),
                    onPressed: () =>
                        ref.read(pendingVisitsProvider.notifier).remove(v.id),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Shortcuts after arriving or leaving. Only what the person set up for
/// the place; it never says how anyone feels or who is fronting.
class LocationMomentCard extends ConsumerWidget {
  const LocationMomentCard({
    super.key,
    required this.moment,
    required this.place,
  });
  final LocationMoment moment;
  final SavedLocation place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = ref.watch(placeMetaProvider(place.id));
    final actions = moment.arrived ? meta.arriveActions : meta.leaveActions;
    final habits = ref.watch(habitsProvider).value ?? const <Habit>[];
    final chosenHabits = habits
        .where((h) => meta.habitIds.contains(h.id))
        .toList();
    bool on(String f) => ref.watch(featureEnabledProvider(f));
    final loc = MaterialLocalizations.of(context);
    final chips = <Widget>[
      for (final a in actions)
        ?switch (a) {
          'journal' when on('journal') => PrismButton(
            label: tr(context, 'Journal check-in', 'Registro en el diario'),
            icon: PhosphorIcons.notebook(),
            density: PrismControlDensity.compact,
            onPressed: () => showJournalEditor(context),
          ),
          'mood' when on('mood') => PrismButton(
            label: tr(context, 'Mood check-in', 'Registro de ánimo'),
            icon: PhosphorIcons.smiley(),
            density: PrismControlDensity.compact,
            onPressed: () => showLogMoodSheet(context),
          ),
          'notes' when on('notes') => PrismButton(
            label: tr(context, 'Notes', 'Notas'),
            icon: PhosphorIcons.note(),
            density: PrismControlDensity.compact,
            onPressed: () => context.go(AppRoutePaths.notes),
          ),
          'school' when on('school') => PrismButton(
            label: tr(context, 'School Life', 'Vida escolar'),
            icon: PhosphorIcons.graduationCap(),
            density: PrismControlDensity.compact,
            onPressed: () => context.go(AppRoutePaths.school),
          ),
          'habits' when on('habits') && chosenHabits.isNotEmpty => PrismButton(
            label: tr(context, 'Habits', 'Hábitos'),
            icon: PhosphorIcons.checkSquare(),
            density: PrismControlDensity.compact,
            onPressed: () => context.go(AppRoutePaths.habits),
          ),
          'grounding' => PrismButton(
            label: tr(context, 'Grounding', 'Anclaje'),
            icon: PhosphorIcons.handPalm(),
            density: PrismControlDensity.compact,
            onPressed: () => PrismSheet.showFullScreen<void>(
              context: context,
              builder: (ctx, _) => SafeArea(
                child: Column(
                  children: [
                    PrismSheetTopBar(title: tr(ctx, 'Grounding', 'Anclaje')),
                    const Expanded(child: ComfortView()),
                  ],
                ),
              ),
            ),
          ),
          _ => null,
        },
    ];
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      accentColor: placeAccent(context, place, meta),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlaceGlyph(place: place, meta: meta, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  moment.arrived
                      ? tr(
                          context,
                          'Arrived at ${place.name} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(moment.at))}',
                          'Llegada a ${place.name} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(moment.at))}',
                        )
                      : tr(
                          context,
                          'Left ${place.name} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(moment.at))}',
                          'Salida de ${place.name} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(moment.at))}',
                        ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PrismIconButton(
                icon: PhosphorIcons.x(),
                size: 32,
                tooltip: tr(context, 'Dismiss', 'Cerrar'),
                onPressed: () =>
                    ref.read(locationMomentProvider.notifier).dismiss(),
              ),
            ],
          ),
          if (moment.arrived &&
              actions.contains('welcome') &&
              meta.greeting != null) ...[
            const SizedBox(height: 8),
            Text(meta.greeting!, style: theme.textTheme.bodyLarge),
          ],
          if (moment.arrived && meta.arrivalReminder != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(PhosphorIcons.bellSimple(), size: 16),
                const SizedBox(width: 6),
                Expanded(child: Text(meta.arrivalReminder!)),
              ],
            ),
          ],
          if (actions.contains('habits') && chosenHabits.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              chosenHabits.map((h) => '${h.icon ?? '•'} ${h.name}').join('   '),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────── Places ─────────────────────────

class _PlacesTab extends ConsumerStatefulWidget {
  const _PlacesTab();
  @override
  ConsumerState<_PlacesTab> createState() => _PlacesTabState();
}

class _PlacesTabState extends ConsumerState<_PlacesTab> {
  String _q = '';

  LocationHubActions get _hub => ref.read(locationHubActionsProvider);

  Future<void> _reorder(
    List<SavedLocation> group,
    SavedLocation p,
    int delta,
  ) async {
    final list = [...group];
    final i = list.indexWhere((x) => x.id == p.id);
    final j = (i + delta).clamp(0, list.length - 1);
    if (i < 0 || i == j) return;
    list.insert(j, list.removeAt(i));
    final n = ref.read(locationsNotifierProvider.notifier);
    for (var k = 0; k < list.length; k++) {
      if (list[k].sortOrder != k * 10) {
        await n.saveLocation(list[k].copyWith(sortOrder: k * 10));
      }
    }
  }

  Future<void> _placeMenu(SavedLocation p, List<SavedLocation> group) async {
    final meta = ref.read(placeMetaProvider(p.id));
    final folders = ref
        .read(locationSettingsProvider)
        .folders
        .where((f) => f.categoryId == meta.categoryId)
        .toList();
    final rows = <(IconData, String, Future<void> Function(), bool)>[
      (
        PhosphorIcons.arrowSquareOut(),
        tr(context, 'Open', 'Abrir'),
        () async => openPlace(context, p.id),
        false,
      ),
      (
        PhosphorIcons.mapPin(),
        tr(context, 'I’m here now', 'Estoy aquí'),
        () => ref.read(locationsNotifierProvider.notifier).startSession(p.id),
        false,
      ),
      (
        PhosphorIcons.pencilSimple(),
        tr(context, 'Edit', 'Editar'),
        () => showLocationEditor(context, editing: p),
        false,
      ),
      (
        p.isFavorite
            ? PhosphorIcons.star(PhosphorIconsStyle.fill)
            : PhosphorIcons.star(),
        p.isFavorite
            ? tr(context, 'Remove favourite', 'Quitar favorito')
            : tr(context, 'Favourite', 'Favorito'),
        () => ref
            .read(locationsNotifierProvider.notifier)
            .saveLocation(p.copyWith(isFavorite: !p.isFavorite)),
        false,
      ),
      if (folders.isNotEmpty || meta.folderId != null)
        (
          PhosphorIcons.folder(),
          tr(context, 'Move to folder…', 'Mover a carpeta…'),
          () => _pickFolder(p, folders),
          false,
        ),
      (
        PhosphorIcons.arrowUp(),
        tr(context, 'Move up', 'Subir'),
        () => _reorder(group, p, -1),
        false,
      ),
      (
        PhosphorIcons.arrowDown(),
        tr(context, 'Move down', 'Bajar'),
        () => _reorder(group, p, 1),
        false,
      ),
      (
        PhosphorIcons.trash(),
        tr(context, 'Delete', 'Eliminar'),
        () async {
          final ok = await PrismDialog.confirm(
            context: context,
            title: tr(context, 'Delete “${p.name}”?', '¿Eliminar «${p.name}»?'),
            message: tr(
              context,
              'Past visits stay in your history.',
              'Las visitas pasadas se quedan en tu historial.',
            ),
            confirmLabel: tr(context, 'Delete', 'Eliminar'),
            cancelLabel: tr(context, 'Cancel', 'Cancelar'),
            destructive: true,
          );
          if (ok) await _hub.deletePlace(p.id);
        },
        true,
      ),
    ];
    await PrismSheet.show<void>(
      context: context,
      title: p.name,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, run, destructive) in rows)
              PrismListRow(
                dense: true,
                leading: Icon(icon),
                title: Text(label),
                destructive: destructive,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await run();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFolder(
    SavedLocation p,
    List<LocationFolder> folders,
  ) async {
    final current = ref.read(placeMetaProvider(p.id)).folderId;
    final picked = await PrismSheet.show<String>(
      context: context,
      title: tr(context, 'Move to folder', 'Mover a carpeta'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrismListRow(
              dense: true,
              title: Text(tr(ctx, 'No folder', 'Sin carpeta')),
              selected: current == null,
              onTap: () => Navigator.of(ctx).pop(''),
            ),
            for (final f in folders)
              PrismListRow(
                dense: true,
                leading: Icon(PhosphorIcons.folder()),
                title: Text(f.name),
                selected: current == f.id,
                onTap: () => Navigator.of(ctx).pop(f.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _hub.savePlace(p.id, {'folder': picked.isEmpty ? null : picked});
  }

  Future<void> _newFolder(String categoryId) async {
    final c = TextEditingController();
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: tr(context, 'New folder', 'Nueva carpeta'),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(
              controller: c,
              autofocus: true,
              labelText: tr(ctx, 'Name', 'Nombre'),
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Create', 'Crear'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    final name = c.text.trim();
    c.dispose();
    if (ok == true && name.isNotEmpty) await _hub.addFolder(name, categoryId);
  }

  Future<void> _categoryMenu(
    LocationCategory c,
    LocationSettings settings,
  ) async {
    final hasBanner = settings.categoryBanners.containsKey(c.id);
    final rows = <(IconData, String, Future<void> Function())>[
      (
        PhosphorIcons.plus(),
        tr(context, 'Add a place here', 'Añadir un lugar aquí'),
        () => showLocationEditor(context, categoryId: c.id),
      ),
      (
        PhosphorIcons.folderPlus(),
        tr(context, 'New folder', 'Nueva carpeta'),
        () => _newFolder(c.id),
      ),
      (
        PhosphorIcons.image(),
        hasBanner
            ? tr(context, 'Change banner', 'Cambiar banner')
            : tr(context, 'Add banner', 'Añadir banner'),
        () async {
          final id = await PrismMedia.pickImage(
            ref,
            spec: PrismCropSpec.banner,
          );
          if (id != null) await _hub.setCategoryBanner(c.id, id);
        },
      ),
      if (hasBanner)
        (
          PhosphorIcons.imageBroken(),
          tr(context, 'Remove banner', 'Quitar banner'),
          () => _hub.setCategoryBanner(c.id, null),
        ),
      (
        PhosphorIcons.arrowUp(),
        tr(context, 'Move category up', 'Subir categoría'),
        () => _hub.moveCategory(c.id, -1),
      ),
      (
        PhosphorIcons.arrowDown(),
        tr(context, 'Move category down', 'Bajar categoría'),
        () => _hub.moveCategory(c.id, 1),
      ),
    ];
    await PrismSheet.show<void>(
      context: context,
      title: '${c.emoji} ${c.label(context)}',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, run) in rows)
              PrismListRow(
                dense: true,
                leading: Icon(icon),
                title: Text(label),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await run();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tp = ref.watch(locationPrefsProvider);
    final settings = ref.watch(locationSettingsProvider);
    final metas = ref.watch(placeMetaMapProvider);
    final active = ref.watch(activeLocationSessionProvider);
    final q = _q.trim().toLowerCase();
    final all = ref.watch(sortedSavedLocationsProvider).where((p) {
      if (q.isEmpty) return true;
      final m = metas[p.id];
      return p.name.toLowerCase().contains(q) ||
          (!(m?.hideAddress ?? false) &&
              (p.address ?? '').toLowerCase().contains(q)) ||
          (m?.description ?? '').toLowerCase().contains(q) ||
          settings
              .category(m?.categoryId ?? 'custom')
              .label(context)
              .toLowerCase()
              .contains(q);
    }).toList();
    final layout = tp.layout;
    final prefs = ref.read(locationPrefsProvider.notifier);

    Widget card(SavedLocation p, List<SavedLocation> group) => PlaceCard(
      place: p,
      layout: layout == 'map' ? 'list' : layout,
      isActive: active?.locationId == p.id,
      onTap: () => openPlace(context, p.id),
      onLongPress: () => _placeMenu(p, group),
    );

    final favourites = all.where((p) => p.isFavorite).toList();
    final children = <Widget>[
      PrismTextField(
        hintText: tr(context, 'Search places', 'Buscar lugares'),
        prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18),
        onChanged: (v) => setState(() => _q = v),
      ),
      const SizedBox(height: 10),
      PrismSegmentedControl<String>(
        segments: [
          PrismSegment(value: 'list', label: tr(context, 'List', 'Lista')),
          PrismSegment(
            value: 'compact',
            label: tr(context, 'Compact', 'Compacto'),
          ),
          PrismSegment(
            value: 'banner',
            label: tr(context, 'Banners', 'Banners'),
          ),
          PrismSegment(value: 'map', label: tr(context, 'Map', 'Mapa')),
        ],
        selected: layout,
        onChanged: (v) => prefs.update({'layout': v}),
      ),
      const SizedBox(height: 6),
    ];

    if (layout == 'map') {
      children.add(
        LocationMapView(
          height: 360,
          onOpenPlace: (id) => openPlace(context, id),
        ),
      );
    }

    if (all.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            q.isEmpty
                ? tr(
                    context,
                    'No places yet. Tap + to save one.',
                    'Aún no hay lugares. Toca + para guardar uno.',
                  )
                : tr(context, 'No places match.', 'Ningún lugar coincide.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    } else {
      if (favourites.isNotEmpty && q.isEmpty) {
        children.add(
          LocSectionHeader(tr(context, '★ Favourites', '★ Favoritos')),
        );
        for (final p in favourites) {
          children.add(card(p, favourites));
        }
      }
      for (final c in settings.allCategories) {
        final inCat = all
            .where((p) => (metas[p.id]?.categoryId ?? 'custom') == c.id)
            .toList();
        final folders = settings.folders
            .where((f) => f.categoryId == c.id)
            .toList();
        if (inCat.isEmpty && folders.isEmpty) continue;
        final collapsed = tp.collapsed.contains(c.id) && q.isEmpty;
        final banner = settings.categoryBanners[c.id];
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            child: PrismSurface(
              padding: EdgeInsets.zero,
              onTap: () {
                final set = {...tp.collapsed};
                set.contains(c.id) ? set.remove(c.id) : set.add(c.id);
                prefs.update({'collapsed': set.toList()});
              },
              onLongPress: () => _categoryMenu(c, settings),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (banner != null)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(PrismTokens.radiusMedium),
                      ),
                      child: SizedBox(
                        height: 64,
                        child: PrismMediaView(id: banner),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                    child: Row(
                      children: [
                        Text(c.emoji, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${c.label(context)} · ${inCat.length}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PrismIconButton(
                          icon: PhosphorIcons.dotsThree(),
                          size: 34,
                          tooltip: tr(
                            context,
                            'Category options',
                            'Opciones de categoría',
                          ),
                          onPressed: () => _categoryMenu(c, settings),
                        ),
                        Icon(
                          collapsed
                              ? PhosphorIcons.caretRight()
                              : PhosphorIcons.caretDown(),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        if (collapsed) continue;
        for (final f in folders) {
          final inFolder = inCat
              .where((p) => metas[p.id]?.folderId == f.id)
              .toList();
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 0, 6),
              child: Row(
                children: [
                  Icon(PhosphorIcons.folder(), size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${f.name} · ${inFolder.length}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  PrismIconButton(
                    icon: PhosphorIcons.trash(),
                    size: 30,
                    iconSize: 16,
                    tooltip: tr(context, 'Delete folder', 'Eliminar carpeta'),
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(
                        context: context,
                        title: tr(
                          context,
                          'Delete folder “${f.name}”?',
                          '¿Eliminar la carpeta «${f.name}»?',
                        ),
                        message: tr(
                          context,
                          'Places inside stay in the category.',
                          'Los lugares se quedan en la categoría.',
                        ),
                        confirmLabel: tr(context, 'Delete', 'Eliminar'),
                        cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                        destructive: true,
                      );
                      if (ok) await _hub.removeFolder(f.id);
                    },
                  ),
                ],
              ),
            ),
          );
          for (final p in inFolder) {
            children.add(
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: card(p, inFolder),
              ),
            );
          }
        }
        final loose = inCat.where((p) {
          final fid = metas[p.id]?.folderId;
          return fid == null || !folders.any((f) => f.id == fid);
        }).toList();
        for (final p in loose) {
          children.add(card(p, loose));
        }
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            tr(
              context,
              'Tap a category to fold it; long-press a place or category for more.',
              'Toca una categoría para plegarla; mantén pulsado para más opciones.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: children,
    );
  }
}

// ───────────────────────── Home card (kept for Home) ─────────────────────────

/// The open location session with a live timer (used on Home).
class ActiveLocationCard extends ConsumerWidget {
  const ActiveLocationCard({
    super.key,
    required this.session,
    required this.location,
    this.compact = false,
  });

  final LocationSession session;
  final SavedLocation? location;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final meta = location == null
        ? null
        : ref.watch(placeMetaProvider(location!.id));
    final loc = MaterialLocalizations.of(context);
    return PrismSurface(
      tone: PrismSurfaceTone.strong,
      padding: EdgeInsets.all(compact ? 12 : 16),
      onTap: location == null
          ? () => showLocationSessionSheet(context, editing: session)
          : () => context.go(AppRoutePaths.locationPlace(location!.id)),
      child: Row(
        children: [
          PlaceGlyph(place: location, meta: meta, size: compact ? 36 : 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  location == null
                      ? tr(context, 'Deleted place', 'Lugar eliminado')
                      : tr(
                          context,
                          'At ${location!.name}',
                          'En ${location!.name}',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                LiveTicker(
                  builder: (context, now) => Text(
                    tr(
                      context,
                      '${shortDuration(session.durationAt(now))} · since ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(session.startedAt))}',
                      '${shortDuration(session.durationAt(now))} · desde ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(session.startedAt))}',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          PrismButton(
            label: tr(context, 'End', 'Terminar'),
            density: PrismControlDensity.compact,
            onPressed: () =>
                ref.read(locationsNotifierProvider.notifier).stopSession(),
          ),
        ],
      ),
    );
  }
}

/// Places sorted for pickers elsewhere (kept for compatibility).
SavedLocation? placeById(List<SavedLocation> list, String id) =>
    list.firstWhereOrNull((p) => p.id == id);
