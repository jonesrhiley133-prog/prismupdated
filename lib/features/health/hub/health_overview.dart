import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/hub/finance_charts.dart' show FinDonut, FinRing;
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_appts.dart';
import 'package:prism_plurality/features/health/hub/health_digest.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/health/hub/health_log_modes.dart';
import 'package:prism_plurality/features/health/hub/health_meds.dart';
import 'package:prism_plurality/features/health/hub/health_records.dart';
import 'package:prism_plurality/features/health/symptom_catalog.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// Sections of the Health hub. The first three names stay as they were so
/// older deep links (?tab=map) keep working.
enum HealthSection { overview, timeline, calendar, map, episodes, meds, appts, therapy, triggers, records, insights }

String healthSectionLabel(HealthSection s, bool es) => switch (s) {
  HealthSection.overview => es ? 'Resumen' : 'Overview',
  HealthSection.timeline => es ? 'Registros' : 'Logs',
  HealthSection.calendar => es ? 'Calendario' : 'Calendar',
  HealthSection.map => es ? 'Mapa corporal' : 'Body Map',
  HealthSection.episodes => es ? 'Episodios' : 'Episodes',
  HealthSection.meds => es ? 'Medicamentos' : 'Medications',
  HealthSection.appts => es ? 'Citas' : 'Appointments',
  HealthSection.therapy => es ? 'Terapia' : 'Therapy',
  HealthSection.triggers => es ? 'Detonantes' : 'Triggers',
  HealthSection.records => es ? 'Constantes y archivos' : 'Vitals & Files',
  HealthSection.insights => es ? 'Tendencias' : 'Insights',
};

IconData healthSectionIcon(HealthSection s) => switch (s) {
  HealthSection.overview => PhosphorIcons.squaresFour(),
  HealthSection.timeline => PhosphorIcons.listBullets(),
  HealthSection.calendar => PhosphorIcons.calendarDots(),
  HealthSection.map => PhosphorIcons.person(),
  HealthSection.episodes => PhosphorIcons.folders(),
  HealthSection.meds => PhosphorIcons.pill(),
  HealthSection.appts => PhosphorIcons.calendarPlus(),
  HealthSection.therapy => PhosphorIcons.notebook(),
  HealthSection.triggers => PhosphorIcons.lightning(),
  HealthSection.records => PhosphorIcons.heartbeat(),
  HealthSection.insights => PhosphorIcons.sparkle(),
};

/// What the Overview needs from the screen: records already filtered by
/// the alter picker, and navigation back into the hub.
class HealthOverviewData {
  const HealthOverviewData({
    required this.checkins,
    required this.followups,
    required this.episodes,
    required this.spots,
    required this.onSection,
    required this.onLog,
    required this.onOpenEntry,
  });
  final List<TrackerRecord> checkins;
  final List<TrackerRecord> followups;
  final List<TrackerRecord> episodes;
  final List<BodySpot> spots;
  final ValueChanged<HealthSection> onSection;
  final VoidCallback onLog;
  final ValueChanged<String> onOpenEntry;
}

// ───────────────────────────── Top of page ─────────────────────────────

/// "How are you feeling today?" with the main log button. The greeting can
/// be reworded or switched off in Health settings.
class HealthHeroBanner extends ConsumerWidget {
  const HealthHeroBanner({super.key, required this.onLog});
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final s = ref.watch(healthSettingsProvider);
    final button = PrismButton(
      label: es ? 'Registrar cómo me siento' : 'Log How I Feel',
      icon: PhosphorIcons.stethoscope(),
      tone: PrismButtonTone.filled,
      expanded: true,
      onPressed: onLog,
    );
    if (!s.greeting) return button;
    final title = (s.greetingText?.trim().isNotEmpty ?? false) ? s.greetingText!.trim() : (es ? '¿Cómo te sientes hoy?' : 'How are you feeling today?');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // A soft wash of the accent across the card.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primaryContainer, Color.alphaBlend(cs.primary.withValues(alpha: 0.16), cs.primaryContainer)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      child: Stack(
        children: [
          // Decorative scene drawn from icons in the theme's colours.
          Positioned(
            right: -6,
            bottom: -10,
            child: ExcludeSemantics(
              child: Icon(PhosphorIcons.clipboardText(PhosphorIconsStyle.duotone), size: 112, color: cs.primary.withValues(alpha: 0.28)),
            ),
          ),
          Positioned(right: 18, top: 14, child: ExcludeSemantics(child: Icon(PhosphorIcons.moonStars(PhosphorIconsStyle.fill), size: 26, color: cs.primary.withValues(alpha: 0.6)))),
          Positioned(right: 70, top: 30, child: ExcludeSemantics(child: Icon(PhosphorIcons.sparkle(PhosphorIconsStyle.fill), size: 12, color: cs.primary.withValues(alpha: 0.7)))),
          Positioned(right: 44, bottom: 30, child: ExcludeSemantics(child: Icon(PhosphorIcons.heartbeat(PhosphorIconsStyle.bold), size: 30, color: cs.primary.withValues(alpha: 0.5)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 70),
                  child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: cs.onPrimaryContainer)),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 70),
                  child: Text(
                    es ? 'Registra síntomas, cuidados y mantente al día con tu salud en un solo lugar.' : 'Log symptoms, track care, and keep up with your health in one place.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: cs.onPrimaryContainer.withValues(alpha: 0.85)),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(width: 260, child: button),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick Log · Add Symptom · Log Med · Add Visit · Scan · Voice · Custom.
class HealthQuickActions extends ConsumerWidget {
  const HealthQuickActions({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final tiles = [
      HubTile(icon: PhosphorIcons.lightning(), label: es ? 'Rápido' : 'Quick Log', onTap: () => showQuickHealthLog(context)),
      HubTile(icon: PhosphorIcons.stethoscope(), label: es ? 'Síntoma' : 'Add Symptom', onTap: data.onLog),
      HubTile(icon: PhosphorIcons.pill(), label: es ? 'Dosis' : 'Log Med', onTap: () => showLogDoseSheet(context)),
      HubTile(icon: PhosphorIcons.calendarPlus(), label: es ? 'Cita' : 'Add Visit', onTap: () => showApptEditor(context)),
      HubTile(icon: PhosphorIcons.scan(), label: es ? 'Escanear' : 'Scan', onTap: () => scanHealthDocument(context, ref)),
      HubTile(icon: PhosphorIcons.microphone(), label: es ? 'Voz' : 'Voice', onTap: () => recordHealthVoiceNote(context, ref)),
      HubTile(icon: PhosphorIcons.sparkle(), label: es ? 'Plantilla' : 'Custom', onTap: () => showTemplatePicker(context)),
    ];
    return HubTileGrid(tiles: tiles, columns: 4);
  }
}

class _Shortcut {
  const _Shortcut(this.icon, this.en, this.es, this.go);
  final IconData icon;
  final String en;
  final String es;
  final void Function(BuildContext) go;
}

/// The row of places, as in the reference: Health's own sections, and
/// redirects to the pages Prism already has (Sleep, Nutrition, Fitness,
/// Cycle, Mood, Habits) rather than copies of them.
class HealthShortcutRow extends StatelessWidget {
  const HealthShortcutRow({super.key, required this.data});
  final HealthOverviewData data;

  static List<_Shortcut> all(HealthOverviewData d) => [
    _Shortcut(PhosphorIcons.firstAidKit(), 'Symptoms', 'Síntomas', (_) => d.onSection(HealthSection.timeline)),
    _Shortcut(PhosphorIcons.person(), 'Body Map', 'Mapa', (_) => d.onSection(HealthSection.map)),
    _Shortcut(PhosphorIcons.folderPlus(), 'Conditions', 'Condiciones', (c) => showConditionsPage(c)),
    _Shortcut(PhosphorIcons.pill(), 'Medications', 'Medicamentos', (_) => d.onSection(HealthSection.meds)),
    _Shortcut(PhosphorIcons.calendarPlus(), 'Appointments', 'Citas', (_) => d.onSection(HealthSection.appts)),
    _Shortcut(PhosphorIcons.heartbeat(), 'Vitals', 'Constantes', (_) => d.onSection(HealthSection.records)),
    _Shortcut(PhosphorIcons.clipboardText(), 'Care Plans', 'Episodios', (_) => d.onSection(HealthSection.episodes)),
    _Shortcut(PhosphorIcons.bed(), 'Sleep', 'Sueño', (c) => c.push(AppRoutePaths.sleepLog)),
    _Shortcut(PhosphorIcons.drop(), 'Hydration', 'Hidratación', (c) => c.push(AppRoutePaths.nutrition)),
    _Shortcut(PhosphorIcons.forkKnife(), 'Nutrition', 'Nutrición', (c) => c.push(AppRoutePaths.nutrition)),
    _Shortcut(PhosphorIcons.personSimpleRun(), 'Activity', 'Actividad', (c) => c.push(AppRoutePaths.fitness)),
    _Shortcut(PhosphorIcons.smiley(), 'Mood', 'Ánimo', (c) => c.push(AppRoutePaths.mood)),
    _Shortcut(PhosphorIcons.flowerLotus(), 'Cycle', 'Ciclo', (c) => c.push(AppRoutePaths.cycle)),
    _Shortcut(PhosphorIcons.target(), 'Goals', 'Metas', (c) => c.push(AppRoutePaths.habits)),
    _Shortcut(PhosphorIcons.files(), 'Notes & Files', 'Notas y archivos', (_) => d.onSection(HealthSection.records)),
    _Shortcut(PhosphorIcons.chartLineUp(), 'Insights', 'Tendencias', (_) => d.onSection(HealthSection.insights)),
  ];

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final list = all(data);
    final shown = list.take(7).toList();
    Widget item(IconData icon, String label, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: 74,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 26, color: cs.primary),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: theme.textTheme.labelMedium)),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: lookFillOf(context, cs.surfaceContainer.withValues(alpha: 0.92)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (final s in shown) item(s.icon, es ? s.es : s.en, () => s.go(context)),
            item(PhosphorIcons.dotsNine(), es ? 'Más' : 'More', () => _more(context, list, es)),
          ],
        ),
      ),
    );
  }

  void _more(BuildContext context, List<_Shortcut> list, bool es) {
    PrismSheet.show<void>(
      context: context,
      title: es ? 'Todo en Salud' : 'Everything in Health',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: HubTileGrid(
          columns: 4,
          tiles: [
            for (final s in list)
              HubTile(
                icon: s.icon,
                label: es ? s.es : s.en,
                onTap: () {
                  Navigator.of(ctx).pop();
                  s.go(context);
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Today ─────────────────────────────

String _ml(int ml) => ml >= 1000 ? '${(ml / 1000).toStringAsFixed(1)} L' : '$ml mL';

/// Today's Health: what has been logged today, as a checklist. The ring
/// counts entries; it is not a wellness score.
class HealthTodayCard extends StatelessWidget {
  const HealthTodayCard({super.key, required this.digest, required this.data});
  final HealthDigest digest;
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = digest;
    final done = {for (final c in d.checklist) c.$1: c.$2};
    final rows = <(String, IconData, String, VoidCallback)>[
      ('meds', PhosphorIcons.pill(), d.doses.scheduled == 0 ? (es ? 'Medicación (—)' : 'Meds (—)') : (es ? 'Medicación (${d.doses.taken}/${d.doses.scheduled})' : 'Meds (${d.doses.taken}/${d.doses.scheduled})'), () => data.onSection(HealthSection.meds)),
      ('hydration', PhosphorIcons.drop(), d.goalMl == null ? (es ? 'Hidratación (${_ml(d.waterMl)})' : 'Hydration (${_ml(d.waterMl)})') : (es ? 'Hidratación (${_ml(d.waterMl)} / ${_ml(d.goalMl!)})' : 'Hydration (${_ml(d.waterMl)} / ${_ml(d.goalMl!)})'), () => context.push(AppRoutePaths.nutrition)),
      ('meals', PhosphorIcons.forkKnife(), es ? 'Comidas (${d.mealsToday})' : 'Meals (${d.mealsToday})', () => context.push(AppRoutePaths.nutrition)),
      ('sleep', PhosphorIcons.bed(), d.sleepLast == null ? (es ? 'Sueño (—)' : 'Sleep (—)') : (es ? 'Sueño (${fmtDuration(d.sleepLast!)})' : 'Sleep (${fmtDuration(d.sleepLast!)})'), () => context.push(AppRoutePaths.sleepLog)),
      ('activity', PhosphorIcons.personSimpleRun(), d.steps == null && d.activeMinutes == null ? (es ? 'Actividad (—)' : 'Activity (—)') : (es ? 'Actividad (${d.steps ?? 0} pasos)' : 'Activity (${NumberFormat.decimalPattern().format(d.steps ?? 0)} steps)'), () => context.push(AppRoutePaths.fitness)),
    ];
    final ring = SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        children: [
          FinRing(fraction: d.loggedCount / 5, size: 112, showLabel: false),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(PhosphorIcons.heartbeat(PhosphorIconsStyle.fill), color: cs.primary, size: 22),
              Text('${d.loggedCount}/5', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(es ? 'registrado hoy' : 'logged today', style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        ],
      ),
    );
    final list = Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: HubInset(
              onTap: r.$4,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(done[r.$1] == true ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square(), size: 20, color: done[r.$1] == true ? cs.primary : cs.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Icon(r.$2, size: 16, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(child: Text(r.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
          ),
      ],
    );
    final appt = d.nextAppt;
    return HubCard(
      title: es ? 'Salud de hoy' : 'Today’s Health',
      icon: PhosphorIcons.stethoscope(),
      trailing: Text(DateFormat.MMMEd(context.dateLocale).format(d.now), style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(es ? 'Un vistazo rápido a tus registros y metas.' : 'A quick look at your logs and goals.', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) => c.maxWidth < 330
                ? Column(children: [ring, const SizedBox(height: 10), list])
                : Row(crossAxisAlignment: CrossAxisAlignment.center, children: [ring, const SizedBox(width: 14), Expanded(child: list)]),
          ),
          const SizedBox(height: 4),
          _KeyValue(icon: PhosphorIcons.lightning(), label: es ? 'Síntomas registrados' : 'Symptoms logged', value: '${d.symptomsToday}', onTap: () => data.onSection(HealthSection.timeline)),
          _KeyValue(
            icon: PhosphorIcons.calendarBlank(),
            label: es ? 'Próxima cita' : 'Upcoming visit',
            value: appt == null ? '—' : relativeDays(appt.start, d.now, es),
            onTap: () => data.onSection(HealthSection.appts),
          ),
        ],
      ),
    );
  }
}

String relativeDays(DateTime at, DateTime now, bool es) {
  final days = DateTime(at.year, at.month, at.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 0) return es ? 'Hoy' : 'Today';
  if (days == 1) return es ? 'Mañana' : 'Tomorrow';
  if (days < 0) return es ? 'Hace ${-days} días' : '${-days} days ago';
  return es ? 'En $days días' : 'In $days days';
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.icon, required this.label, required this.value, this.onTap, this.pill = false});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: cs.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
            if (pill)
              HubPill(value)
            else
              Text(value, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
            if (onTap != null) ...[const SizedBox(width: 4), Icon(PhosphorIcons.caretRight(), size: 16, color: cs.onSurfaceVariant)],
          ],
        ),
      ),
    );
  }
}

/// Mood · Energy · Pain Level · Body Temp, from today's Mood check-in, the
/// strongest symptom logged today and the latest temperature.
class HealthSnapshotCard extends StatelessWidget {
  const HealthSnapshotCard({super.key, required this.digest, required this.data});
  final HealthDigest digest;
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final d = digest;
    return HubCard(
      title: es ? 'Instantánea de hoy' : 'Today’s Snapshot',
      icon: PhosphorIcons.chartBar(),
      child: Column(
        children: [
          _KeyValue(icon: PhosphorIcons.smiley(), label: es ? 'Ánimo' : 'Mood', value: d.moodToday == null ? '—' : moodWord(d.moodToday!, es), pill: true, onTap: () => context.push(AppRoutePaths.mood)),
          _KeyValue(icon: PhosphorIcons.lightning(), label: es ? 'Energía' : 'Energy', value: d.energyToday == null ? '—' : energyWord(d.energyToday!, es), pill: true, onTap: () => context.push(AppRoutePaths.mood)),
          _KeyValue(icon: PhosphorIcons.bandaids(), label: es ? 'Nivel de dolor' : 'Pain Level', value: d.painToday == null ? (es ? 'Ninguno' : 'None logged') : severityLabel(d.painToday!, es), pill: true, onTap: data.onLog),
          _KeyValue(icon: PhosphorIcons.thermometer(), label: es ? 'Temperatura' : 'Body Temp', value: d.temperature ?? '—', pill: true, onTap: () => showMeasureEditor(context, type: MeasureType.temperature)),
        ],
      ),
    );
  }
}

/// The pill tab bar under the snapshot.
class HealthSectionBar extends StatelessWidget {
  const HealthSectionBar({super.key, required this.selected, required this.onSelect});
  final HealthSection selected;
  final ValueChanged<HealthSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: lookFillOf(context, cs.surfaceContainer.withValues(alpha: 0.92)),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(4),
        children: [
          for (final s in HealthSection.values)
            Semantics(
              selected: s == selected,
              button: true,
              child: Material(
                color: s == selected ? cs.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onSelect(s),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(healthSectionIcon(s), size: 16, color: s == selected ? cs.onPrimary : cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          healthSectionLabel(s, es),
                          style: theme.textTheme.labelLarge?.copyWith(color: s == selected ? cs.onPrimary : cs.onSurface, fontWeight: s == selected ? FontWeight.w700 : null),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Overview modules ─────────────────────────────

String healthModuleLabel(String m, bool es) => switch (m) {
  HealthModule.today => es ? 'Salud de hoy' : 'Today’s Health',
  HealthModule.snapshot => es ? 'Instantánea' : 'Today’s Snapshot',
  HealthModule.ongoing => es ? 'Preocupaciones en curso' : 'Ongoing concerns',
  HealthModule.medications => es ? 'Medicamentos' : 'Medications',
  HealthModule.appointments => es ? 'Citas' : 'Appointments',
  HealthModule.trends => es ? 'Tendencias de salud' : 'Health Trends',
  HealthModule.insights => es ? 'Observaciones' : 'Insights',
  HealthModule.timeline => es ? 'Cronología' : 'Health Log Timeline',
  HealthModule.breakdown => es ? 'Desglose de síntomas' : 'Symptom Breakdown',
  HealthModule.bodyMap => es ? 'Mapa corporal' : 'Body Map',
  HealthModule.episodes => es ? 'Episodios' : 'Episodes',
  HealthModule.metrics => es ? 'Métricas' : 'Metrics',
  HealthModule.focus => es ? 'Enfoque actual' : 'Current Focus',
  HealthModule.documents => es ? 'Documentos' : 'Documents',
  HealthModule.changes => es ? 'Cambios recientes' : 'Recent changes',
  HealthModule.tools => es ? 'Herramientas de cuidado' : 'Care & Wellness Tools',
  _ => m,
};

/// Builds the Overview's modules in the saved order. Half-width modules
/// sit in pairs on wide screens and stack on a phone.
class HealthOverviewModules extends ConsumerWidget {
  const HealthOverviewModules({super.key, required this.data, required this.digest});
  final HealthOverviewData data;
  final HealthDigest digest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(healthSettingsProvider);
    final es = healthEs(context);
    final mods = [for (final m in s.visible) if (m != HealthModule.today && m != HealthModule.snapshot) m];
    Widget? build(String m) => switch (m) {
      HealthModule.ongoing => HealthOngoingCard(data: data),
      HealthModule.focus => HealthFocusCard(digest: digest, data: data),
      HealthModule.metrics => HealthMetricsCard(digest: digest),
      HealthModule.appointments => HealthApptsCard(data: data),
      HealthModule.medications => HealthMedsCard(data: data),
      HealthModule.bodyMap => HealthBodyMapCard(data: data),
      HealthModule.insights => HealthInsightsCard(digest: digest, data: data),
      HealthModule.trends => HealthTrendsCard(digest: digest),
      HealthModule.breakdown => HealthBreakdownCard(digest: digest),
      HealthModule.timeline => HealthTimelineCard(data: data),
      HealthModule.episodes => HealthEpisodesCard(data: data),
      HealthModule.documents => const HealthDocsCard(),
      HealthModule.changes => HealthChangesCard(data: data),
      HealthModule.tools => HealthToolsCard(data: data),
      _ => null,
    };
    final widgets = <(String, Widget)>[
      for (final m in mods)
        if (build(m) case final w?) (m, w),
    ];
    final out = <Widget>[];
    var i = 0;
    while (i < widgets.length) {
      final a = widgets[i];
      final full = s.sizeOf(a.$1) == 'full' || a.$1 == HealthModule.tools;
      if (!full && i + 1 < widgets.length && s.sizeOf(widgets[i + 1].$1) != 'full' && widgets[i + 1].$1 != HealthModule.tools) {
        out.add(HubPair(left: a.$2, right: widgets[i + 1].$2, minWidth: 700));
        i += 2;
      } else {
        out.add(a.$2);
        i++;
      }
      out.add(const SizedBox(height: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...out,
        HealthFilterCompareCard(data: data),
        const SizedBox(height: 12),
        HealthWeekNote(digest: digest),
        const SizedBox(height: 12),
        Center(
          child: PrismButton(
            label: es ? 'Personalizar el resumen' : 'Customize overview',
            icon: PhosphorIcons.gearSix(),
            density: PrismControlDensity.compact,
            onPressed: () => showHealthCustomize(context),
          ),
        ),
      ],
    );
  }
}

/// Ongoing concerns, each with its latest update and "Add update". Updates
/// are appended; earlier ones stay in the history.
class HealthOngoingCard extends ConsumerWidget {
  const HealthOngoingCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final now = DateTime.now();
    final ongoing = [
      for (final c in data.checkins)
        if (latestUpdate(c, data.followups) != OngoingUpdate.resolved && now.difference(c.happenedAt).inDays <= 30 && c.symptoms.isNotEmpty) c,
    ]..sort((a, b) => b.happenedAt.compareTo(a.happenedAt));
    return HubCard(
      title: es ? 'Preocupaciones en curso' : 'Ongoing concerns',
      icon: PhosphorIcons.pulse(),
      onOpen: () => data.onSection(HealthSection.timeline),
      openLabel: es ? 'Ver todo' : 'View All',
      child: ongoing.isEmpty
          ? _Empty(es ? 'Nada en curso ahora mismo.' : 'Nothing ongoing right now.')
          : Column(
              children: [
                for (final c in ongoing.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: HubInset(
                      onTap: () => data.onOpenEntry(c.id),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.symptoms.map((s) => s.label).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(
                                  '${es ? 'Desde' : 'Since'} ${DateFormat.MMMd(context.dateLocale).format(c.happenedAt)} · ${ongoingUpdateLabel(latestUpdate(c, data.followups) ?? OngoingUpdate.still, es)}',
                                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          PrismButton(
                            label: es ? 'Actualizar' : 'Add update',
                            density: PrismControlDensity.compact,
                            onPressed: () => showOngoingUpdate(context, c),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Still happening · Getting better · Getting worse · No noticeable change ·
/// Symptoms changed · Temporarily stopped · Returned · Resolved, plus a note.
Future<void> showOngoingUpdate(BuildContext context, TrackerRecord checkin) {
  final es = healthEs(context);
  return PrismSheet.show<void>(
    context: context,
    title: es ? 'Añadir una actualización' : 'Add update',
    subtitle: checkin.symptoms.map((s) => s.label).join(', '),
    builder: (ctx) => _UpdateForm(checkin: checkin),
  );
}

class _UpdateForm extends ConsumerStatefulWidget {
  const _UpdateForm({required this.checkin});
  final TrackerRecord checkin;
  @override
  ConsumerState<_UpdateForm> createState() => _UpdateFormState();
}

class _UpdateFormState extends ConsumerState<_UpdateForm> {
  String _status = OngoingUpdate.still;
  Severity? _severity;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in OngoingUpdate.values)
                PrismChip(label: ongoingUpdateLabel(s, es), selected: _status == s, onTap: () => setState(() => _status = s)),
            ],
          ),
          HealthFormLabel(es ? 'Intensidad ahora' : 'How strong now', optional: true),
          SeverityPicker(value: _severity, onChanged: (v) => setState(() => _severity = v)),
          HealthFormLabel(es ? 'Nota' : 'Note', optional: true),
          PrismTextField(controller: _note, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences),
          const SizedBox(height: 14),
          PrismButton(
            label: es ? 'Guardar actualización' : 'Save update',
            tone: PrismButtonTone.filled,
            expanded: true,
            onPressed: () async {
              await ref.read(healthHubActionsProvider).addUpdate(widget.checkin, _status, note: _note.text.trim().isEmpty ? null : _note.text.trim(), severity: _severity);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 8), HubDashedButton(label: action!, icon: PhosphorIcons.plus(), onTap: onAction!)],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.fraction);
  final double fraction;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(value: fraction.clamp(0, 1), minHeight: 6, backgroundColor: cs.surfaceContainerHighest, color: cs.primary),
    );
  }
}

/// Current Focus: plain progress on goals already set elsewhere (water goal
/// in Nutrition, ongoing concerns here). Goals themselves live in Habits.
class HealthFocusCard extends StatelessWidget {
  const HealthFocusCard({super.key, required this.digest, required this.data});
  final HealthDigest digest;
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final d = digest;
    final sleepDays = d.sleepWeek.where((m) => m >= 7 * 60).length;
    final mealDays = d.week.length;
    final open = data.checkins.where((c) => latestUpdate(c, data.followups) != OngoingUpdate.resolved && DateTime.now().difference(c.happenedAt).inDays <= 30).length;
    final rows = <(IconData, String, String, double, VoidCallback)>[
      (PhosphorIcons.bed(), es ? 'Dormir 7 h o más' : 'Sleep 7h or more', es ? '$sleepDays de 7 días' : '$sleepDays of 7 days', sleepDays / 7, () => context.push(AppRoutePaths.sleepLog)),
      (PhosphorIcons.drop(), es ? 'Meta de agua' : 'Water goal', es ? '${d.hydrationDays} de 7 días' : '${d.hydrationDays} of 7 days', d.hydrationDays / 7, () => context.push(AppRoutePaths.nutrition)),
      (PhosphorIcons.forkKnife(), es ? 'Comidas regulares' : 'Consistent meals', d.mealsPerDay == null ? '—' : (es ? '${d.mealsPerDay!.toStringAsFixed(1)} al día' : '${d.mealsPerDay!.toStringAsFixed(1)} a day'), ((d.mealsPerDay ?? 0) / 3).clamp(0, 1) * (mealDays > 0 ? 1 : 0), () => context.push(AppRoutePaths.nutrition)),
      (PhosphorIcons.lightning(), es ? 'Seguir síntomas' : 'Manage symptoms', open == 0 ? (es ? 'Nada abierto' : 'Nothing open') : (es ? '$open en curso' : '$open ongoing'), open == 0 ? 1 : 0.5, () => data.onSection(HealthSection.timeline)),
    ];
    return HubCard(
      title: es ? 'Enfoque actual' : 'Current Focus',
      icon: PhosphorIcons.target(),
      onOpen: () => context.push(AppRoutePaths.habits),
      openLabel: es ? 'Metas' : 'Goals',
      child: Column(
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: r.$5,
                child: Row(
                  children: [
                    HubIconBadge(r.$1, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(r.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                              Text(r.$3, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _Bar(r.$4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Heart rate · Sleep · Hydration · Steps, read from Fitness, Sleep and
/// Nutrition. Tapping one opens that page.
class HealthMetricsCard extends StatelessWidget {
  const HealthMetricsCard({super.key, required this.digest});
  final HealthDigest digest;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final d = digest;
    final cups = d.goalMl == null ? null : (d.goalMl! / 250).round().clamp(1, 12);
    final tiles = [
      _Metric(icon: PhosphorIcons.heartbeat(PhosphorIconsStyle.fill), label: es ? 'Pulso' : 'Heart Rate', value: d.heartRate == null ? '—' : '${d.heartRate!.round()} bpm', chart: _Wave(), onTap: () => context.push(AppRoutePaths.fitness)),
      _Metric(icon: PhosphorIcons.moon(PhosphorIconsStyle.fill), label: es ? 'Sueño' : 'Sleep', value: d.sleepLast == null ? '—' : fmtDuration(d.sleepLast!), chart: _Bars(d.sleepWeek), onTap: () => context.push(AppRoutePaths.sleepLog)),
      _Metric(
        icon: PhosphorIcons.drop(PhosphorIconsStyle.fill),
        label: es ? 'Hidratación' : 'Hydration',
        value: cups == null ? _ml(d.waterMl) : '${(d.waterMl / 250).floor()} / $cups ${es ? 'vasos' : 'cups'}',
        chart: cups == null ? null : _Drops(filled: (d.waterMl / 250).floor(), total: math.min(cups, 8)),
        onTap: () => context.push(AppRoutePaths.nutrition),
      ),
      _Metric(icon: PhosphorIcons.sneakerMove(PhosphorIconsStyle.fill), label: es ? 'Pasos' : 'Steps', value: d.steps == null ? '—' : NumberFormat.decimalPattern().format(d.steps), chart: _Bars(d.stepsWeek), onTap: () => context.push(AppRoutePaths.fitness)),
    ];
    return HubCard(
      title: es ? 'Métricas' : 'Metrics',
      icon: PhosphorIcons.chartBar(),
      trailing: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showHealthCustomize(context),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(PhosphorIcons.gearSix(), size: 16), const SizedBox(width: 4), Text(es ? 'Personalizar' : 'Customize')]),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = (c.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value, this.chart, required this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final Widget? chart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return HubInset(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium),
                    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(height: 22, child: chart ?? const SizedBox()),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.values);
  final List<int> values;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final max = values.fold<int>(0, math.max);
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (i, v) in values.indexed)
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: Container(
                width: 7,
                height: max == 0 ? 3 : 3 + 19 * v / max,
                decoration: BoxDecoration(color: cs.primary.withValues(alpha: i == values.length - 1 ? 1 : 0.5), borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Drops extends StatelessWidget {
  const _Drops({required this.filled, required this.total});
  final int filled;
  final int total;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            for (var i = 0; i < total; i++)
              Icon(i < filled ? PhosphorIcons.drop(PhosphorIconsStyle.fill) : PhosphorIcons.drop(), size: 16, color: cs.primary),
          ],
        ),
      ),
    );
  }
}

class _Wave extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(painter: _WavePainter(Theme.of(context).colorScheme.primary), size: Size.infinite));
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path();
    for (var x = 0.0; x <= size.width; x += 2) {
      final y = size.height / 2 + math.sin(x / size.width * math.pi * 4) * size.height * 0.3;
      x == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    canvas.drawPath(p, Paint()..color = color.withValues(alpha: 0.7)..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}

/// Date badge, reminder and "Add", as in the reference.
class HealthApptsCard extends ConsumerWidget {
  const HealthApptsCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final list = ref.watch(upcomingAppointmentsProvider);
    final now = DateTime.now();
    return HubCard(
      title: es ? 'Citas' : 'Appointments',
      icon: PhosphorIcons.calendarPlus(),
      onOpen: () => data.onSection(HealthSection.appts),
      openLabel: es ? 'Ver todo' : 'View All',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty) _Empty(es ? 'No hay citas próximas.' : 'No upcoming appointments.'),
          for (final a in list.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HubInset(
                onTap: () => showApptDetail(context, a.id),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
                      child: Column(
                        children: [
                          Text(DateFormat.MMM(context.dateLocale).format(a.start).toUpperCase(), style: theme.textTheme.labelMedium?.copyWith(color: cs.onPrimaryContainer, fontWeight: FontWeight.w700)),
                          Text(DateFormat('dd').format(a.start), style: theme.textTheme.headlineSmall?.copyWith(color: cs.onPrimaryContainer, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          _IconLine(PhosphorIcons.clock(), DateFormat.MMMEd(context.dateLocale).add_jm().format(a.start)),
                          if ((a.facility ?? a.address) != null) _IconLine(PhosphorIcons.mapPin(), (a.facility ?? a.address)!),
                        ],
                      ),
                    ),
                    HubPill(relativeDays(a.start, now, es)),
                  ],
                ),
              ),
            ),
          Row(
            children: [
              if (list.isNotEmpty && a0Reminder(list.first) != null)
                Expanded(child: Align(alignment: Alignment.centerLeft, child: HubPill(a0Reminder(list.first)!(es), icon: PhosphorIcons.bell())))
              else
                const Spacer(),
              PrismButton(label: es ? 'Añadir' : 'Add', icon: PhosphorIcons.plus(), density: PrismControlDensity.compact, onPressed: () => showApptEditor(context)),
            ],
          ),
        ],
      ),
    );
  }

  static String Function(bool)? a0Reminder(Appointment a) {
    if (a.remindMinutes.isEmpty) return null;
    final m = a.remindMinutes.reduce(math.max);
    return (es) => m >= 1440
        ? (es ? 'Recordatorio: ${m ~/ 1440} día(s) antes' : 'Reminder: ${m ~/ 1440} day${m >= 2880 ? 's' : ''} before')
        : (es ? 'Recordatorio: $m min antes' : 'Reminder: $m min before');
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

/// Today's doses with checkboxes, the 7-day record ring and refill notes.
class HealthMedsCard extends ConsumerWidget {
  const HealthMedsCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final meds = [for (final m in ref.watch(medicationsProvider)) if (!m.archived) m];
    final events = ref.watch(medEventsProvider);
    final now = DateTime.now();
    final slots = doseSchedule(meds, events, now);
    final asNeeded = [for (final m in meds) if (m.asNeeded && m.activeOn(now)) m];
    final summary = doseSummary(meds, events, now);
    final refill = [for (final m in meds) if (m.refillSoon(now)) m];
    return HubCard(
      title: es ? 'Medicamentos' : 'Medications',
      icon: PhosphorIcons.pill(),
      onOpen: () => data.onSection(HealthSection.meds),
      openLabel: es ? 'Gestionar' : 'Manage',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (meds.isEmpty) _Empty(es ? 'Aún no hay medicamentos.' : 'No medications yet.', action: es ? 'Añadir medicamento' : 'Add medication', onAction: () => showMedEditor(context)),
          for (final s in slots.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: HubInset(
                onTap: () => showDoseSheet(context, s),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  children: [
                    HubIconBadge(medFormIcon(s.med.form), size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.med.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          Text([?s.med.strength, DateFormat.jm(context.dateLocale).format(s.scheduled)].join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    if (s.event != null) HubPill(medStatusLabel(s.event!.status, es)),
                    Checkbox(
                      value: s.event != null && MedStatus.counts(s.event!.status),
                      onChanged: s.event != null
                          ? (_) => showDoseSheet(context, s)
                          : (_) => confirmDose(context, ref, s.med, MedStatus.taken, scheduled: s.scheduled),
                    ),
                  ],
                ),
              ),
            ),
          for (final m in asNeeded.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: HubInset(
                onTap: () => confirmDose(context, ref, m, MedStatus.taken),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    HubIconBadge(medFormIcon(m.form), size: 34),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${m.name}${m.strength == null ? '' : ' · ${m.strength}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall)),
                    HubPill(es ? 'Según necesidad' : 'As needed'),
                  ],
                ),
              ),
            ),
          if (summary.scheduled > 0)
            HubInset(
              onTap: () => data.onSection(HealthSection.meds),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: Stack(alignment: Alignment.center, children: [
                      FinRing(fraction: summary.taken / summary.scheduled, size: 52, showLabel: false),
                      Text('${(summary.taken * 100 / summary.scheduled).round()}%', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(es ? 'Registro (7 días)' : 'Recorded doses (7 days)', style: theme.textTheme.titleSmall),
                        Text(es ? '${summary.taken} de ${summary.scheduled} dosis tomadas' : '${summary.taken} of ${summary.scheduled} doses taken', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Icon(PhosphorIcons.caretRight(), size: 16),
                ],
              ),
            ),
          for (final m in refill.take(1)) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(color: cs.errorContainer.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Icon(PhosphorIcons.bell(), color: cs.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(es ? 'Reposición pronto' : 'Refill Needed Soon', style: theme.textTheme.titleSmall?.copyWith(color: cs.onErrorContainer, fontWeight: FontWeight.w700)),
                        Text(
                          m.daysLeft() == null ? m.name : (es ? '${m.name} · ~${m.daysLeft()} días' : '${m.name} · ~${m.daysLeft()} days left'),
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onErrorContainer),
                        ),
                      ],
                    ),
                  ),
                  PrismButton(label: es ? 'Repuesto' : 'Refill', density: PrismControlDensity.compact, onPressed: () => showRefillSheet(context, m)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Body Map card: a figure with the latest areas and "Add Area".
class HealthBodyMapCard extends StatelessWidget {
  const HealthBodyMapCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final recent = [...data.spots]..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    final seen = <String>{};
    final areas = [
      for (final s in recent)
        if (seen.add('${s.regionId}|${s.side.name}')) s,
    ].take(3).toList();
    return HubCard(
      title: es ? 'Mapa corporal' : 'Body Map',
      icon: PhosphorIcons.person(),
      onOpen: () => data.onSection(HealthSection.map),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 84,
              height: 170,
              decoration: BoxDecoration(color: cs.primaryContainer.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(18)),
              child: Icon(PhosphorIcons.person(PhosphorIconsStyle.fill), size: 120, color: cs.primary.withValues(alpha: 0.55)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (areas.isEmpty) _Empty(es ? 'Registra y sigue molestias por zona.' : 'Log and track discomfort by area.'),
                for (final s in areas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: HubInset(
                      onTap: () => data.onSection(HealthSection.map),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.placeLabel(es), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                if (s.descriptors.isNotEmpty)
                                  Text(s.descriptors.map((d) => d.label).take(2).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          Icon(PhosphorIcons.caretRight(), size: 14),
                        ],
                      ),
                    ),
                  ),
                HubDashedButton(label: es ? 'Añadir zona' : 'Add Area', icon: PhosphorIcons.plus(), onTap: () => data.onSection(HealthSection.map)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Factual observations, one at a time with page dots, plus shortcuts.
class HealthInsightsCard extends StatefulWidget {
  const HealthInsightsCard({super.key, required this.digest, required this.data});
  final HealthDigest digest;
  final HealthOverviewData data;
  @override
  State<HealthInsightsCard> createState() => _HealthInsightsCardState();
}

class _HealthInsightsCardState extends State<HealthInsightsCard> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final list = widget.digest.insights;
    final i = list.isEmpty ? 0 : _i % list.length;
    return HubCard(
      title: es ? 'Observaciones' : 'Insights',
      icon: PhosphorIcons.sparkle(),
      onOpen: () => widget.data.onSection(HealthSection.insights),
      openLabel: es ? 'Ver detalles' : 'View Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty)
            _Empty(es ? 'Las observaciones aparecen cuando hay algunos días registrados.' : 'Insights appear once a few days are logged.')
          else ...[
            HubInset(
              onTap: () => setState(() => _i++),
              child: Row(
                children: [
                  HubIconBadge(PhosphorIcons.lightbulb(), size: 40),
                  const SizedBox(width: 12),
                  Expanded(child: Text(es ? list[i].es : list[i].en, style: theme.textTheme.bodyMedium)),
                  Icon(PhosphorIcons.caretRight(), size: 16, semanticLabel: es ? 'Siguiente' : 'Next'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var k = 0; k < list.length; k++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: k == i ? cs.primary : cs.outlineVariant),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HubPill(es ? 'Sueño' : 'Sleep', icon: PhosphorIcons.bed(), onTap: () => context.push(AppRoutePaths.sleepLog)),
              HubPill(es ? 'Hidratación' : 'Hydration', icon: PhosphorIcons.drop(), onTap: () => context.push(AppRoutePaths.nutrition)),
              HubPill(es ? 'Medicación' : 'Medication', icon: PhosphorIcons.pill(), onTap: () => widget.data.onSection(HealthSection.meds)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Symptoms, severity and mood over the past 7 days.
class HealthTrendsCard extends StatelessWidget {
  const HealthTrendsCard({super.key, required this.digest});
  final HealthDigest digest;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final w = digest.week;
    final maxSym = w.fold<int>(1, (m, d) => math.max(m, d.symptoms));
    final series = <(String, Color, List<double?>)>[
      (es ? 'Síntomas' : 'Symptoms', cs.primary, [for (final d in w) d.symptoms / maxSym]),
      (es ? 'Dolor' : 'Pain', cs.tertiary, [for (final d in w) d.severity == null ? null : d.severity! / 4]),
      (es ? 'Ánimo' : 'Mood', cs.secondary, [for (final d in w) d.mood == null ? null : (d.mood! - 1) / 4]),
    ];
    final summary = [
      for (final d in w) '${DateFormat.MMMd(context.dateLocale).format(d.day)}: ${d.symptoms}',
    ].join(', ');
    return HubCard(
      title: es ? 'Tendencias de salud' : 'Health Trends',
      icon: PhosphorIcons.chartLineUp(),
      trailing: HubPill(es ? 'Últimos 7 días' : 'Past 7 Days'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: es ? 'Síntomas por día: $summary' : 'Symptoms per day: $summary',
            child: SizedBox(
              height: 140,
              child: CustomPaint(painter: TrendPainter(series: [for (final s in series) (s.$2, s.$3)], grid: cs.outlineVariant.withValues(alpha: 0.4))),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final d in w)
                Expanded(child: Text(DateFormat.E(context.dateLocale).format(d.day), textAlign: TextAlign.center, style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant))),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            children: [
              for (final s in series)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: s.$2, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(s.$1, style: theme.textTheme.labelMedium),
                ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lines through 0–1 values; gaps where a day has nothing recorded.
class TrendPainter extends CustomPainter {
  TrendPainter({required this.series, required this.grid});
  final List<(Color, List<double?>)> series;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()..color = grid..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = 6 + (size.height - 12) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    for (final (color, values) in series) {
      if (values.isEmpty) continue;
      final step = size.width / values.length;
      Offset at(int i, double v) => Offset(step * (i + 0.5), 6 + (size.height - 12) * (1 - v));
      final line = Paint()..color = color..strokeWidth = 2.4..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final dot = Paint()..color = color;
      Path? path;
      for (var i = 0; i < values.length; i++) {
        final v = values[i];
        if (v == null) {
          if (path != null) canvas.drawPath(path, line);
          path = null;
          continue;
        }
        final o = at(i, v.clamp(0, 1));
        path == null ? (path = Path()..moveTo(o.dx, o.dy)) : path.lineTo(o.dx, o.dy);
        canvas.drawCircle(o, 3.5, dot);
      }
      if (path != null) canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(TrendPainter old) => true;
}

/// Symptom categories logged over the past 7 days.
class HealthBreakdownCard extends StatelessWidget {
  const HealthBreakdownCard({super.key, required this.digest});
  final HealthDigest digest;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final entries = digest.breakdown.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = entries.take(4).toList();
    final other = entries.skip(4).fold<int>(0, (n, e) => n + e.value);
    final total = entries.fold<int>(0, (n, e) => n + e.value);
    final colors = [cs.primary, cs.tertiary, cs.secondary, cs.error, cs.outline];
    final rows = <(String, int)>[
      for (final e in top) (symptomCategoryLabel(e.key, es), e.value),
      if (other > 0) (es ? 'Otros' : 'Other', other),
    ];
    return HubCard(
      title: es ? 'Desglose de síntomas' : 'Symptom Breakdown',
      icon: PhosphorIcons.chartPieSlice(),
      child: total == 0
          ? _Empty(es ? 'Nada registrado en los últimos 7 días.' : 'Nothing logged in the last 7 days.')
          : Row(
              children: [
                FinDonut(
                  values: [for (final r in rows) r.$2],
                  colors: colors,
                  center: '${digest.logs7}',
                  caption: es ? 'registros (7 días)' : 'logs (7 days)',
                  semanticSummary: rows.map((r) => '${r.$1} ${r.$2}').join(', '),
                  size: 120,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      for (final (i, r) in rows.indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i], shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(r.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
                              Text('${(r.$2 * 100 / total).round()}%', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// The latest entries with their severity and who they are about.
class HealthTimelineCard extends ConsumerWidget {
  const HealthTimelineCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final now = DateTime.now();
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = {for (final m in ref.watch(userVisibleMembersProvider).value ?? const <Member>[]) m.id: m};
    final items = <(DateTime, String, String?, Severity?, String?, VoidCallback)>[
      for (final c in data.checkins)
        (
          c.happenedAt,
          c.symptoms.isEmpty ? (c.body ?? (es ? 'Registro' : 'Entry')) : c.symptoms.map((s) => s.label).join(', '),
          now.difference(c.createdAt).inHours < 12 ? (es ? 'NUEVO' : 'NEW ENTRY') : null,
          c.symptoms.map((s) => s.severity).whereType<Severity>().where((s) => s != Severity.unsure).fold<Severity?>(null, (a, b) => a == null || b.index > a.index ? b : a),
          attributionText(Attribution.of(c), members, es, preferDisplayName: prefer),
          () => data.onOpenEntry(c.id),
        ),
      for (final s in data.spots)
        if (s.checkinId == null && s.at != null)
          (s.at!, es ? 'Actualización del mapa corporal' : 'Body Map Update', null, null, s.placeLabel(es), () => data.onSection(HealthSection.map)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return HubCard(
      title: es ? 'Cronología de salud' : 'Health Log Timeline',
      icon: PhosphorIcons.listBullets(),
      onOpen: () => data.onSection(HealthSection.timeline),
      openLabel: es ? 'Filtrar' : 'Filter',
      child: items.isEmpty
          ? _Empty(es ? 'Aún no hay registros.' : 'No entries yet.', action: es ? 'Registrar' : 'Log something', onAction: data.onLog)
          : Column(
              children: [
                for (final (i, it) in items.take(4).indexed)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: it.$6,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Column(
                              children: [
                                Container(width: 2, height: 10, color: i == 0 ? Colors.transparent : cs.outlineVariant),
                                Container(width: 12, height: 12, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
                                Expanded(child: Container(width: 2, color: i == math.min(items.length, 4) - 1 ? Colors.transparent : cs.outlineVariant)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (it.$3 != null) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                          decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(6)),
                                          child: Text(it.$3!, style: theme.textTheme.labelSmall?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w700)),
                                        ),
                                        const SizedBox(width: 6),
                                      ] else
                                        Text(dayHeading(context, it.$1), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                                      const Spacer(),
                                      Text(clockTime(context, it.$1), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                                    ],
                                  ),
                                  Text(it.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                                  Row(
                                    children: [
                                      if (it.$4 != null) ...[SeverityTag(it.$4!), const SizedBox(width: 8)],
                                      if (it.$5 != null)
                                        Expanded(child: Text(it.$5!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Icon(PhosphorIcons.caretRight(), size: 14, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class HealthEpisodesCard extends StatelessWidget {
  const HealthEpisodesCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final active = [for (final e in data.episodes) if (e.episodeActive) e];
    return HubCard(
      title: es ? 'Episodios' : 'Episodes',
      icon: PhosphorIcons.folders(),
      onOpen: () => data.onSection(HealthSection.episodes),
      child: active.isEmpty
          ? _Empty(es ? 'No hay episodios abiertos.' : 'No open episodes.')
          : Column(
              children: [
                for (final e in active.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: HubInset(
                      onTap: () => data.onSection(HealthSection.episodes),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall)),
                          HubPill(episodeStatusLabel(e.episodeStatus, es, custom: e.str('customStatus'))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class HealthDocsCard extends ConsumerWidget {
  const HealthDocsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final docs = ref.watch(healthDocsProvider);
    return HubCard(
      title: es ? 'Documentos' : 'Documents',
      icon: PhosphorIcons.files(),
      onOpen: () => showDocsPage(context),
      child: docs.isEmpty
          ? _Empty(es ? 'Guarda informes, resultados y notas.' : 'Keep reports, results and notes here.', action: es ? 'Añadir' : 'Add', onAction: () => showDocEditor(context))
          : Column(
              children: [
                for (final d in docs.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: HubInset(
                      onTap: () => showDocEditor(context, existing: d),
                      child: Row(children: [
                        Icon(docKindIcon(d.kind), size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text(DateFormat.MMMd(context.dateLocale).format(d.at), style: Theme.of(context).textTheme.labelSmall),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// The latest updates added to ongoing concerns.
class HealthChangesCard extends StatelessWidget {
  const HealthChangesCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final byId = {for (final c in data.checkins) c.id: c};
    final ups = [for (final f in data.followups) if (byId.containsKey(f.parentId)) f]..sort((a, b) => b.happenedAt.compareTo(a.happenedAt));
    return HubCard(
      title: es ? 'Cambios recientes' : 'Recent changes',
      icon: PhosphorIcons.clockCounterClockwise(),
      child: ups.isEmpty
          ? _Empty(es ? 'Aún no hay actualizaciones.' : 'No updates yet.')
          : Column(
              children: [
                for (final f in ups.take(4))
                  _KeyValue(
                    icon: PhosphorIcons.arrowsClockwise(),
                    label: byId[f.parentId]!.symptoms.map((s) => s.label).join(', '),
                    value: ongoingUpdateLabel(f.str('status') ?? '', es),
                    onTap: () => data.onOpenEntry(f.parentId!),
                  ),
                Align(alignment: Alignment.centerRight, child: Text(dayHeading(context, ups.first.happenedAt), style: theme.textTheme.labelSmall)),
              ],
            ),
    );
  }
}

/// Care & Wellness Tools: each opens the page Prism already has for it.
class HealthToolsCard extends StatelessWidget {
  const HealthToolsCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final tiles = [
      HubTile(icon: PhosphorIcons.bed(PhosphorIconsStyle.duotone), label: es ? 'Sueño' : 'Sleep Tracker', onTap: () => context.push(AppRoutePaths.sleepLog)),
      HubTile(icon: PhosphorIcons.drop(PhosphorIconsStyle.duotone), label: es ? 'Hidratación' : 'Hydration', onTap: () => context.push(AppRoutePaths.nutrition)),
      HubTile(icon: PhosphorIcons.bowlFood(PhosphorIconsStyle.duotone), label: es ? 'Nutrición' : 'Nutrition', onTap: () => context.push(AppRoutePaths.nutrition)),
      HubTile(icon: PhosphorIcons.flowerLotus(PhosphorIconsStyle.duotone), label: es ? 'Ciclo / hormonas' : 'Cycle / Hormones', onTap: () => context.push(AppRoutePaths.cycle)),
      HubTile(icon: PhosphorIcons.heartbeat(PhosphorIconsStyle.duotone), label: es ? 'Constantes' : 'Vitals', onTap: () => data.onSection(HealthSection.records)),
      HubTile(icon: PhosphorIcons.notebook(PhosphorIconsStyle.duotone), label: es ? 'Notas y archivos' : 'Notes & Files', onTap: () => showDocsPage(context)),
    ];
    return HubCard(
      title: es ? 'Herramientas de cuidado' : 'Care & Wellness Tools',
      icon: PhosphorIcons.leaf(),
      trailing: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showHealthCustomize(context),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(PhosphorIcons.gearSix(), size: 16), const SizedBox(width: 4), Text(es ? 'Personalizar' : 'Customize')]),
        ),
      ),
      child: HubTileGrid(tiles: tiles, columns: 6),
    );
  }
}

/// Filters & Compare: date range, alter and type filters on the log, and
/// comparing two periods.
class HealthFilterCompareCard extends StatelessWidget {
  const HealthFilterCompareCard({super.key, required this.data});
  final HealthOverviewData data;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return HubCard(
      title: es ? 'Filtros y comparar' : 'Filters & Compare',
      icon: PhosphorIcons.funnelSimple(),
      onOpen: () => data.onSection(HealthSection.timeline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HubPill(es ? 'Fechas' : 'Date Range', icon: PhosphorIcons.calendarBlank(), onTap: () => data.onSection(HealthSection.timeline)),
              HubPill(es ? 'Alter' : 'Alter', icon: PhosphorIcons.usersThree(), onTap: () => data.onSection(HealthSection.timeline)),
              HubPill(es ? 'Tipo' : 'Type', icon: PhosphorIcons.tag(), onTap: () => data.onSection(HealthSection.timeline)),
            ],
          ),
          const SizedBox(height: 8),
          _KeyValue(icon: PhosphorIcons.chartBar(), label: es ? 'Comparar periodos' : 'Compare Periods', value: '', onTap: () => data.onSection(HealthSection.insights)),
        ],
      ),
    );
  }
}

/// "This Week": a plain summary of what was logged, without praise or
/// streaks.
class HealthWeekNote extends StatelessWidget {
  const HealthWeekNote({super.key, required this.digest});
  final HealthDigest digest;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = digest;
    final parts = <String>[
      es ? '${d.logs7} registros de salud' : '${d.logs7} health logs',
      if (d.avgSleep != null) es ? 'sueño medio ${fmtDuration(d.avgSleep!)}' : 'average sleep ${fmtDuration(d.avgSleep!)}',
      if (d.goalMl != null) es ? 'meta de agua ${d.hydrationDays}/7 días' : 'water goal ${d.hydrationDays}/7 days',
      if (d.activityDays > 0) es ? 'actividad ${d.activityDays}/7 días' : 'activity ${d.activityDays}/7 days',
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          ExcludeSemantics(child: Icon(PhosphorIcons.moonStars(PhosphorIconsStyle.duotone), size: 46, color: cs.onSecondaryContainer)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(es ? 'Esta semana' : 'This Week', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: cs.onSecondaryContainer)),
                const SizedBox(height: 4),
                Text('${parts.join(' · ')}.', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSecondaryContainer)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Customize ─────────────────────────────

/// Reorder, hide and resize Overview modules; greeting and severity style.
Future<void> showHealthCustomize(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _Customize(scroll: scroll),
);

class _Customize extends ConsumerWidget {
  const _Customize({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(healthSettingsProvider);
    final act = ref.read(healthHubActionsProvider);
    final order = s.order;
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: es ? 'Personalizar Salud' : 'Customize Health', canSave: true, onSave: () => Navigator.of(context).pop()),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                HealthFormLabel(es ? 'Saludo diario' : 'Daily greeting', top: 8),
                PrismSwitchRow(title: es ? 'Mostrar el saludo' : 'Show the greeting', value: s.greeting, onChanged: (v) => act.updateSettings({'greeting': v})),
                if (s.greeting)
                  PrismTextField(
                    initialValue: s.greetingText,
                    hintText: es ? '¿Cómo te sientes hoy?' : 'How are you feeling today?',
                    onChanged: (v) => act.updateSettings({'greetingText': v}),
                  ),
                HealthFormLabel(es ? 'Estilo de intensidad' : 'Severity style'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in SeverityStyle.values)
                      PrismChip(label: severityStyleLabel(v, es), selected: s.severityStyle == v, onTap: () => act.updateSettings({'severity': v})),
                  ],
                ),
                HealthFormLabel(es ? 'Módulos del resumen' : 'Overview modules'),
                Text(es ? 'Mantén pulsado y arrastra para reordenar.' : 'Hold and drag to reorder.', style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (a, b) {
                    final next = [...order];
                    final m = next.removeAt(a);
                    next.insert(b > a ? b - 1 : b, m);
                    act.updateSettings({'order': next});
                  },
                  children: [
                    for (final (i, m) in order.indexed)
                      Padding(
                        key: ValueKey(m),
                        padding: const EdgeInsets.only(bottom: 6),
                        child: HubInset(
                          child: Row(
                            children: [
                              ReorderableDragStartListener(index: i, child: Icon(PhosphorIcons.dotsSixVertical(), semanticLabel: es ? 'Mover' : 'Move')),
                              const SizedBox(width: 8),
                              Expanded(child: Text(healthModuleLabel(m, es))),
                              IconButton(
                                tooltip: s.sizeOf(m) == 'full' ? (es ? 'Media anchura' : 'Half width') : (es ? 'Ancho completo' : 'Full width'),
                                icon: Icon(s.sizeOf(m) == 'full' ? PhosphorIcons.arrowsInLineHorizontal() : PhosphorIcons.arrowsOutLineHorizontal(), size: 18),
                                onPressed: () {
                                  final sizes = {...?(s.record?.fields['sizes'] as Map?)?.cast<String, Object?>()};
                                  sizes[m] = s.sizeOf(m) == 'full' ? 'half' : 'full';
                                  act.updateSettings({'sizes': sizes});
                                },
                              ),
                              Switch.adaptive(
                                value: !s.hidden.contains(m),
                                onChanged: (v) {
                                  final hidden = {...s.hidden};
                                  v ? hidden.remove(m) : hidden.add(m);
                                  act.updateSettings({'hidden': hidden.toList()});
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                PrismButton(
                  label: es ? 'Restablecer' : 'Reset to default',
                  icon: PhosphorIcons.arrowCounterClockwise(),
                  onPressed: () => act.updateSettings({
                    'order': HealthModule.all,
                    'hidden': [for (final m in HealthModule.all) if (!HealthModule.defaults.contains(m)) m],
                    'sizes': <String, Object?>{},
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String severityStyleLabel(String v, bool es) => switch (v) {
  SeverityStyle.words => es ? 'Palabras' : 'Words',
  SeverityStyle.numbers => es ? 'Números 0–10' : 'Numbers 0–10',
  SeverityStyle.descriptive => es ? 'Descriptivo' : 'Descriptive',
  SeverityStyle.colours => es ? 'Colores' : 'Colours',
  SeverityStyle.custom => es ? 'Personalizado' : 'Custom',
  _ => es ? 'Sin intensidad' : 'No severity',
};

/// Phosphor icon for a medication form.
IconData medFormIcon(String form) => switch (form) {
  MedForm.liquid => PhosphorIcons.flask(),
  MedForm.injection => PhosphorIcons.syringe(),
  MedForm.inhaler => PhosphorIcons.wind(),
  MedForm.topical => PhosphorIcons.handPalm(),
  MedForm.drops => PhosphorIcons.eyedropper(),
  MedForm.patch => PhosphorIcons.bandaids(),
  MedForm.spray => PhosphorIcons.sprayBottle(),
  _ => PhosphorIcons.pill(),
};
