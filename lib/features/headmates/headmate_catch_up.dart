import 'package:intl/intl.dart';

import 'package:prism_plurality/shared/widgets/prism_spinner.dart';
import 'package:prism_plurality/features/care/care_needs.dart' show showNeedsCheck;
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/headmates/headmate_data.dart';
import 'package:prism_plurality/features/headmates/headmate_rules.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/hub/health_handoff.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

/// When [memberId] was last out before now: the end of their previous
/// stretch of fronting, or when they last marked the catch-up as read,
/// whichever is later. Null when they've never fronted.
DateTime? catchUpSince(String memberId, List<FsSession> sessions, DateTime? seen, DateTime now) {
  final mine = [for (final s in sessions) if (s.memberId == memberId) s]..sort((a, b) => b.start.compareTo(a.start));
  DateTime? currentStart;
  for (final s in mine) {
    if (s.end == null || s.end!.isAfter(now)) {
      currentStart = s.start;
      break;
    }
  }
  final cutoff = currentStart ?? now;
  DateTime? lastEnd;
  for (final s in mine) {
    final e = s.end;
    if (e != null && !e.isAfter(cutoff) && (lastEnd == null || e.isAfter(lastEnd))) lastEnd = e;
  }
  if (lastEnd == null) return seen;
  if (seen != null && seen.isAfter(lastEnd)) return seen;
  return lastEnd;
}

/// "What did I miss?": everything logged while a headmate was away.
class CatchUpView extends ConsumerStatefulWidget {
  const CatchUpView({super.key, this.memberId});
  final String? memberId;
  @override
  ConsumerState<CatchUpView> createState() => _CatchUpViewState();
}

class _CatchUpViewState extends ConsumerState<CatchUpView> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final es = Localizations.localeOf(context).languageCode == 'es';
    final members = hmMembers(ref);
    final fronter = ref.watch(currentFronterProvider).value?.id;
    final who = _picked ?? widget.memberId ?? fronter ?? members.firstOrNull?.id;
    final names = ref.watch(memberNameMapProvider);
    final source = ref.watch(fsSourceProvider);
    final now = DateTime.now();

    final picker = HmMemberChips(selected: {?who}, multi: false, onChanged: (s) => setState(() => _picked = s.firstOrNull));
    if (who == null) {
      return HubCard(child: Text(tr(context, 'Add headmates to use catch-up.', 'Añade headmates para ponerte al día.'), style: theme.textTheme.bodyMedium));
    }
    if (!source.hasValue) return Padding(padding: const EdgeInsets.all(32), child: Center(child: PrismSpinner(color: Theme.of(context).colorScheme.primary)));
    final seenState = ref.watch(catchUpSeenProvider);
    final sessions = source.value!.sessions;
    final rawSince = catchUpSince(who, sessions, seenState.seen[who], now);
    final since = rawSince ?? now.subtract(const Duration(days: 3));
    bool inGap(DateTime t) => t.isAfter(since) && !t.isAfter(now);
    final df = DateFormat.MMMEd(context.dateLocale).add_jm();
    final time = DateFormat.jm(context.dateLocale);

    // Who fronted while they were away.
    final minutes = <String, int>{};
    var switches = 0;
    for (final s in sessions) {
      if (s.memberId == who) continue;
      final end = s.end ?? now;
      if (!end.isAfter(since)) continue;
      final a = s.start.isAfter(since) ? s.start : since;
      minutes[s.memberId] = (minutes[s.memberId] ?? 0) + end.difference(a).inMinutes;
      if (inGap(s.start)) switches++;
    }
    final fronted = minutes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final moods = [for (final MoodEntry m in ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[]) if (inGap(m.recordedAt.toLocal())) m];
    final doses = [for (final e in ref.watch(medEventsProvider)) if (inGap(e.at)) e]..sort((a, b) => a.at.compareTo(b.at));
    final appts = ref.watch(appointmentsProvider);
    final visits = [for (final a in appts) if (inGap(a.start) && a.status != ApptStatus.cancelled) a];
    final soon = [for (final a in appts) if (a.isUpcoming && a.start.difference(now).inDays < 7) a];
    final checkins = [
      for (final r in ref.watch(visibleHealthRecordsProvider).value ?? const <TrackerRecord>[])
        if (r.kind == TrackerKind.healthCheckin && inGap(r.happenedAt)) r,
    ];
    final dxLocked = ref.watch(dxSettingsProvider).lock;
    final dx = dxLocked ? const <DxEntry>[] : [for (final e in ref.watch(dxEntriesProvider)) if (!e.record.isPrivate && inGap(e.sortTime.toLocal())) e];
    final agreements = [for (final a in ref.watch(agreementsProvider)) if (inGap(a.record.modifiedAt.toLocal())) a];
    final plans = [for (final p in ref.watch(frontPlansProvider)) if (p.memberId == who && !p.past) p].take(3).toList();
    final cues = [for (final c in ref.watch(cuesProvider)) if (c.seen.any(inGap)) c];

    String dur(int m) => m >= 60 ? '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m' : '${m}m';
    final away = now.difference(since);
    final awayText = away.inDays >= 1
        ? tr(context, '${away.inDays} day${away.inDays == 1 ? '' : 's'}', '${away.inDays} día${away.inDays == 1 ? '' : 's'}')
        : tr(context, '${away.inHours}h ${away.inMinutes % 60}m', '${away.inHours} h ${away.inMinutes % 60} min');

    Widget section(String title, IconData icon, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HubCard(title: title, icon: icon, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );
    Widget line(String text, {String? trailing, IconData? icon, VoidCallback? onTap}) => InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 16, color: cs.onSurfaceVariant), const SizedBox(width: 8)],
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
            if (trailing != null) Text(trailing, style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
            if (onTap != null) ...[const SizedBox(width: 4), Icon(PhosphorIcons.caretRight(), size: 14, color: cs.onSurfaceVariant)],
          ],
        ),
      ),
    );

    final sections = <Widget>[
      if (fronted.isNotEmpty)
        section(tr(context, 'Who was out', 'Quién estuvo al frente'), PhosphorIcons.users(), [
          for (final e in fronted.take(6)) line(names[e.key] ?? tr(context, 'Unknown', 'Desconocido'), trailing: dur(e.value)),
          if (switches > 0) line(tr(context, '$switches switch${switches == 1 ? '' : 'es'}', '$switches cambio${switches == 1 ? '' : 's'}'), icon: PhosphorIcons.arrowsLeftRight()),
        ]),
      if (doses.isNotEmpty)
        section(tr(context, 'Medication', 'Medicación'), PhosphorIcons.pill(), [
          for (final d in doses.reversed.take(6))
            line(
              '${d.record.title} · ${_medStatus(context, d.status)}${d.author != null && names[d.author] != null ? ' · ${names[d.author]}' : ''}',
              trailing: df.format(d.at),
            ),
        ]),
      if (visits.isNotEmpty || soon.isNotEmpty)
        section(tr(context, 'Appointments', 'Citas'), PhosphorIcons.stethoscope(), [
          for (final a in visits)
            line(a.title, trailing: df.format(a.start), icon: PhosphorIcons.checkCircle(), onTap: a.hasAfterVisit ? () => showVisitHandoff(context, a.id) : null),
          for (final a in soon) line(a.title, trailing: df.format(a.start), icon: PhosphorIcons.calendarBlank()),
        ]),
      if (moods.isNotEmpty)
        section(tr(context, 'Mood', 'Ánimo'), PhosphorIcons.smiley(), [
          line(
            tr(context, '${moods.length} check-in${moods.length == 1 ? '' : 's'}', '${moods.length} registro${moods.length == 1 ? '' : 's'}'),
            trailing: tr(
              context,
              'avg ${(moods.map((m) => m.mood).reduce((a, b) => a + b) / moods.length).toStringAsFixed(1)} / 5',
              'media ${(moods.map((m) => m.mood).reduce((a, b) => a + b) / moods.length).toStringAsFixed(1)} / 5',
            ),
          ),
          for (final m in moods.where((m) => (m.note ?? '').trim().isNotEmpty).take(3))
            line('"${m.note!.trim()}"', trailing: time.format(m.recordedAt.toLocal())),
        ]),
      if (checkins.isNotEmpty)
        section(tr(context, 'Health', 'Salud'), PhosphorIcons.heartbeat(), [
          for (final r in checkins.take(5))
            line(
              r.symptoms.map((s) => s.severity == null ? s.label : '${s.label} (${severityLabel(s.severity!, es)})').join(', ').ifBlank(tr(context, 'Check-in', 'Registro')),
              trailing: df.format(r.happenedAt),
            ),
        ]),
      if (dx.isNotEmpty)
        section(tr(context, 'Dissociation', 'Disociación'), Icons.blur_on, [
          line(tr(context, '${dx.length} entr${dx.length == 1 ? 'y' : 'ies'} logged', '${dx.length} entrada${dx.length == 1 ? '' : 's'}')),
        ]),
      if (cues.isNotEmpty)
        section(tr(context, 'Triggers & glimmers noticed', 'Detonantes y destellos'), PhosphorIcons.sparkle(), [
          for (final c in cues.take(5)) line(c.title, icon: c.glimmer ? PhosphorIcons.sparkle() : PhosphorIcons.lightning()),
        ]),
      if (agreements.isNotEmpty)
        section(tr(context, 'Agreements changed', 'Acuerdos cambiados'), PhosphorIcons.handshake(), [
          for (final a in agreements) line(a.title, onTap: () => showAgreementEditorFor(context, a)),
        ]),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        picker,
        const SizedBox(height: 12),
        HubCard(
          child: Row(
            children: [
              HubIconBadge(PhosphorIcons.clockCounterClockwise(), size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, 'While ${names[who] ?? 'you'} was away', 'Mientras ${names[who] ?? 'no estabas'} no estaba'),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      rawSince == null
                          ? tr(context, 'No earlier time out found, so this shows the last 3 days.', 'No hay frente anterior, así que muestra los últimos 3 días.')
                          : tr(context, 'Since ${df.format(since)} · $awayText', 'Desde ${df.format(since)} · $awayText'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (plans.isNotEmpty)
          section(tr(context, 'Planned for you', 'Planeado para ti'), PhosphorIcons.calendarCheck(), [
            for (final p in plans) line(p.title, trailing: df.format(p.start)),
          ]),
        if (sections.isEmpty)
          HubCard(
            child: Text(
              tr(context, 'Nothing was logged in that time.', 'No se registró nada en ese tiempo.'),
              style: theme.textTheme.bodyMedium,
            ),
          )
        else
          ...sections,
        const SizedBox(height: 4),
        PrismButton(
          label: tr(context, 'I\'m caught up', 'Ya estoy al día'),
          icon: PhosphorIcons.check(),
          tone: PrismButtonTone.filled,
          expanded: true,
          onPressed: () async {
            final st = ref.read(catchUpSeenProvider);
            final seen = {for (final e in st.seen.entries) e.key: e.value.toUtc().toIso8601String(), who: DateTime.now().toUtc().toIso8601String()};
            final n = ref.read(trackerNotifierProvider.notifier);
            if (st.record == null) {
              await n.create(kind: HmKind.catchUp, fields: {'seen': seen}, isPrivate: true);
            } else {
              await n.save(st.record!.withFields({'seen': seen}));
            }
            if (context.mounted) PrismToast.success(context, message: tr(context, 'Caught up', 'Al día'));
          },
        ),
        const SizedBox(height: 8),
        PrismButton(
          label: tr(context, 'Check the body’s basic needs', 'Repasar las necesidades del cuerpo'),
          icon: PhosphorIcons.checkCircle(),
          expanded: true,
          onPressed: () => showNeedsCheck(context),
        ),
        const SizedBox(height: 8),
        Text(
          tr(context, 'Only what was logged in Prism shows here. Private entries stay hidden.', 'Solo aparece lo registrado en Prism. Las entradas privadas siguen ocultas.'),
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

String _medStatus(BuildContext c, String s) => switch (s) {
  MedStatus.taken => tr(c, 'taken', 'tomada'),
  MedStatus.late => tr(c, 'taken late', 'tomada tarde'),
  MedStatus.missed => tr(c, 'missed', 'olvidada'),
  MedStatus.skipped => tr(c, 'skipped', 'saltada'),
  _ => s,
};

extension on String {
  String ifBlank(String other) => trim().isEmpty ? other : this;
}
