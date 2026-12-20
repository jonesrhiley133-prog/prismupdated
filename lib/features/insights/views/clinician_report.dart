import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/experiences/export_kit.dart';
import 'package:prism_plurality/features/fronting/views/sleep_calendar.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/health/health_model.dart';
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/insights/utils/clinician_pdf.dart';
import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';
import 'package:prism_plurality/features/insights/views/cross_patterns_section.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/features/sleep_log/utils/sleep_log.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_checkbox_row.dart';

/// A PDF for a therapist or doctor: the user picks the dates, sections and
/// headmates, and nothing leaves the phone until they share it.
Future<void> showClinicianReport(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ClinicianReport(scroll: scroll),
);

enum ReportPart { sleep, fronting, mood, health, dissociation, patterns }

const _system = 'system';

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

class _ClinicianReport extends ConsumerStatefulWidget {
  const _ClinicianReport({required this.scroll});
  final ScrollController? scroll;

  @override
  ConsumerState<_ClinicianReport> createState() => _ClinicianReportState();
}

class _ClinicianReportState extends ConsumerState<_ClinicianReport> {
  int _days = 30;
  DateTimeRange? _custom;
  final _parts = {...ReportPart.values};

  /// null means everyone; otherwise member ids plus [_system].
  Set<String>? _who;
  bool _names = false;
  bool _busy = false;

  (DateTime, DateTime) get _range {
    if (_custom != null) return (_d(_custom!.start), _d(_custom!.end));
    final to = _d(DateTime.now());
    return (DateTime(to.year, to.month, to.day - (_days - 1)), to);
  }

  bool _in(DateTime t) {
    final (from, to) = _range;
    final x = _d(t.toLocal());
    return !x.isBefore(from) && !x.isAfter(to);
  }

  bool _includes(String? memberId) {
    final w = _who;
    if (w == null) return true;
    return memberId == null ? w.contains(_system) : w.contains(memberId);
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final (from, to) = _range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: DateTimeRange(start: from, end: to),
    );
    if (picked != null) setState(() => _custom = picked);
  }

  ReportDoc _build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    String t(String en, String sp) => es ? sp : en;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(locale);
    final short = DateFormat.MMMd(locale);
    final time = DateFormat.jm(locale);
    final (from, to) = _range;
    final now = DateTime.now();
    final periodDays = to.difference(from).inDays + 1;
    final prefer = ref.read(memberNamePreferDisplayProvider);
    final members = {for (final m in ref.read(allMembersProvider).value ?? const <Member>[]) m.id: m};

    // Without names, headmates become "Headmate A", "Headmate B"…
    final aliases = <String, String>{};
    String who(String? id) {
      if (id == null) return t('Whole system', 'Todo el sistema');
      if (_names && members[id] != null) return memberLabel(members[id]!, preferDisplayName: prefer);
      return aliases.putIfAbsent(id, () {
        final n = aliases.length;
        final letter = String.fromCharCode(65 + n % 26) + (n >= 26 ? '${n ~/ 26}' : '');
        return t('Headmate $letter', 'Headmate $letter');
      });
    }

    String hours(double h) => '${h.toStringAsFixed(1)} h';
    String dur(Duration d) {
      final h = d.inHours, m = d.inMinutes % 60;
      return h == 0 ? '${m}m' : '${h}h ${m.toString().padLeft(2, '0')}m';
    }

    String pct(num v) => '${(v * 100).round()}%';
    String loggedOf(Set<DateTime> s) => '${s.length} / $periodDays';
    final sections = <ReportSection>[];

    if (_parts.contains(ReportPart.sleep)) {
      final all = ref.read(allSleepSessionsProvider).value ?? const [];
      final nights = [
        for (final s in all)
          if (_in(sleepNightOf(s.startTime)) && _includes(s.memberId)) s,
      ]..sort((a, b) => a.startTime.compareTo(b.startTime));
      final logged = {for (final s in nights) sleepNightOf(s.startTime)};
      final perNight = <DateTime, double>{};
      for (final s in nights) {
        final n = sleepNightOf(s.startTime);
        perNight[n] = (perNight[n] ?? 0) + s.duration.inMinutes / 60;
      }
      final q = [for (final s in nights) ?qualityScore(s.quality)];
      final avg = perNight.isEmpty ? 0.0 : perNight.values.reduce((a, b) => a + b) / perNight.length;
      sections.add(
        ReportSection(
          title: t('Sleep', 'Sueño'),
          logged: logged,
          facts: [
            (t('Nights logged', 'Noches registradas'), loggedOf(logged)),
            if (perNight.isNotEmpty) (t('Average per night', 'Media por noche'), hours(avg)),
            if (perNight.isNotEmpty) (t('Shortest night', 'Noche más corta'), hours(perNight.values.reduce((a, b) => a < b ? a : b))),
            if (perNight.isNotEmpty) (t('Longest night', 'Noche más larga'), hours(perNight.values.reduce((a, b) => a > b ? a : b))),
            if (q.isNotEmpty) (t('Average quality', 'Calidad media'), '${(q.reduce((a, b) => a + b) / q.length).toStringAsFixed(1)} / 5'),
          ],
          tables: [
            if (nights.isNotEmpty)
              ReportTable(
                [t('Night', 'Noche'), t('Asleep', 'Dormido'), t('Woke', 'Despertó'), t('Length', 'Duración'), t('Quality', 'Calidad')],
                [
                  for (final s in nights)
                    [
                      short.format(sleepNightOf(s.startTime)),
                      time.format(s.startTime.toLocal()),
                      s.endTime == null ? '-' : time.format(s.endTime!.toLocal()),
                      dur(s.duration),
                      qualityScore(s.quality)?.toString() ?? '-',
                    ],
                ],
                flex: const [2, 2, 2, 2, 1.5],
              ),
          ],
          notes: [if (nights.isEmpty) t('No sleep logged in this period.', 'No hay sueño registrado en este periodo.')],
        ),
      );
    }

    if (_parts.contains(ReportPart.fronting)) {
      final source = ref.read(fsSourceProvider).value;
      final mins = <String, int>{};
      final counts = <String, int>{};
      final logged = <DateTime>{};
      var switches = 0;
      final fromT = from, toT = DateTime(to.year, to.month, to.day + 1);
      for (final s in source?.sessions ?? const <FsSession>[]) {
        if (!_includes(s.memberId)) continue;
        final end = s.end ?? now;
        if (!end.isAfter(fromT) || !s.start.isBefore(toT)) continue;
        final a = s.start.isAfter(fromT) ? s.start : fromT;
        final b = end.isBefore(toT) ? end : toT;
        mins[s.memberId] = (mins[s.memberId] ?? 0) + b.difference(a).inMinutes;
        counts[s.memberId] = (counts[s.memberId] ?? 0) + 1;
        if (_in(s.start)) switches++;
        for (var x = _d(a); x.isBefore(b); x = DateTime(x.year, x.month, x.day + 1)) {
          logged.add(x);
        }
      }
      final total = mins.values.fold<int>(0, (a, b) => a + b);
      final ranked = mins.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      sections.add(
        ReportSection(
          title: t('Fronting', 'Frente'),
          logged: logged,
          facts: [
            (t('Days with fronting logged', 'Días con frente registrado'), loggedOf(logged)),
            (t('Fronting changes', 'Cambios de frente'), '$switches'),
            if (periodDays > 0) (t('Changes per day', 'Cambios por día'), (switches / periodDays).toStringAsFixed(1)),
            (t('Headmates who fronted', 'Headmates al frente'), '${mins.length}'),
          ],
          tables: [
            if (ranked.isNotEmpty)
              ReportTable(
                [t('Headmate', 'Headmate'), t('Time', 'Tiempo'), t('Share', 'Parte'), t('Sessions', 'Sesiones')],
                [
                  for (final e in ranked)
                    [who(e.key), dur(Duration(minutes: e.value)), total == 0 ? '-' : pct(e.value / total), '${counts[e.key] ?? 0}'],
                ],
                flex: const [3, 2, 1.5, 1.5],
              ),
          ],
          notes: [if (ranked.isEmpty) t('No fronting logged in this period.', 'No hay frente registrado en este periodo.')],
        ),
      );
    }

    if (_parts.contains(ReportPart.mood)) {
      final moods = [
        for (final MoodEntry m in ref.read(moodEntriesProvider).value ?? const <MoodEntry>[])
          if (_in(m.recordedAt) && _includes(m.memberId)) m,
      ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
      final logged = {for (final m in moods) _d(m.recordedAt.toLocal())};
      final emotions = <String, int>{};
      for (final m in moods) {
        for (final e in m.emotions) {
          emotions[e] = (emotions[e] ?? 0) + 1;
        }
      }
      final weeks = <DateTime, List<int>>{};
      for (final m in moods) {
        final d = _d(m.recordedAt.toLocal());
        weeks.putIfAbsent(DateTime(d.year, d.month, d.day - (d.weekday - 1)), () => []).add(m.mood);
      }
      double avg(List<int> v) => v.reduce((a, b) => a + b) / v.length;
      final topEmotions = (emotions.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8);
      sections.add(
        ReportSection(
          title: t('Mood', 'Ánimo'),
          logged: logged,
          facts: [
            (t('Days with mood logged', 'Días con ánimo registrado'), loggedOf(logged)),
            (t('Check-ins', 'Registros'), '${moods.length}'),
            if (moods.isNotEmpty) (t('Average mood (1-5)', 'Ánimo medio (1-5)'), avg([for (final m in moods) m.mood]).toStringAsFixed(1)),
            if (moods.isNotEmpty) (t('Lowest logged', 'Más bajo'), '${moods.map((m) => m.mood).reduce((a, b) => a < b ? a : b)}'),
          ],
          tables: [
            if (weeks.length > 1)
              ReportTable(
                [t('Week of', 'Semana del'), t('Average', 'Media'), t('Check-ins', 'Registros')],
                [
                  for (final e in weeks.entries) [short.format(e.key), avg(e.value).toStringAsFixed(1), '${e.value.length}'],
                ],
                caption: t('By week', 'Por semana'),
              ),
            if (emotions.isNotEmpty)
              ReportTable(
                [t('Emotion', 'Emoción'), t('Times', 'Veces')],
                [
                  for (final e in topEmotions) [emotionLabel(e.key), '${e.value}'],
                ],
                caption: t('Most logged emotions', 'Emociones más registradas'),
                flex: const [3, 1],
              ),
          ],
          notes: [if (moods.isEmpty) t('No mood logged in this period.', 'No hay ánimo registrado en este periodo.')],
        ),
      );
    }

    if (_parts.contains(ReportPart.health)) {
      final checkins = [
        for (final r in ref.read(visibleHealthRecordsProvider).value ?? const <TrackerRecord>[])
          if (r.kind == TrackerKind.healthCheckin && _in(r.happenedAt) && _healthIncluded(r)) r,
      ]..sort((a, b) => a.happenedAt.compareTo(b.happenedAt));
      final logged = {for (final r in checkins) _d(r.happenedAt)};
      final bySymptom = <String, (int, Severity?, Set<DateTime>)>{};
      for (final r in checkins) {
        for (final s in r.symptoms) {
          final prev = bySymptom[s.label];
          final was = prev?.$2, now = s.severity;
          final worst = was == null ? now : (now != null && now.index > was.index ? now : was);
          bySymptom[s.label] = ((prev?.$1 ?? 0) + 1, worst, {...?prev?.$3, _d(r.happenedAt)});
        }
      }
      final ranked = bySymptom.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
      String sev(Severity? s) => s == null ? '-' : severityLabel(s, es);
      sections.add(
        ReportSection(
          title: t('Health', 'Salud'),
          logged: logged,
          facts: [
            (t('Days with symptoms logged', 'Días con síntomas'), loggedOf(logged)),
            (t('Check-ins', 'Registros'), '${checkins.length}'),
            (t('Different symptoms', 'Síntomas distintos'), '${bySymptom.length}'),
          ],
          tables: [
            if (ranked.isNotEmpty)
              ReportTable(
                [t('Symptom', 'Síntoma'), t('Times', 'Veces'), t('Days', 'Días'), t('Worst', 'Peor')],
                [
                  for (final e in ranked.take(15)) [e.key, '${e.value.$1}', '${e.value.$3.length}', sev(e.value.$2)],
                ],
                caption: t('Symptoms', 'Síntomas'),
                flex: const [3, 1, 1, 2],
              ),
            if (checkins.isNotEmpty)
              ReportTable(
                [t('When', 'Cuándo'), t('About', 'Sobre'), t('Symptoms and severity', 'Síntomas y gravedad')],
                [
                  for (final r in checkins)
                    [
                      '${short.format(r.happenedAt)} ${time.format(r.happenedAt)}',
                      _healthWho(r, who),
                      r.symptoms.map((s) => s.severity == null ? s.label : '${s.label} (${sev(s.severity)})').join(', '),
                    ],
                ],
                caption: t('Check-ins', 'Registros'),
                flex: const [2, 2, 5],
              ),
          ],
          notes: [if (checkins.isEmpty) t('No health check-ins in this period that you can see.', 'No hay registros de salud visibles en este periodo.')],
        ),
      );
    }

    if (_parts.contains(ReportPart.dissociation)) {
      final settings = ref.read(dxSettingsProvider);
      if (settings.lock) {
        sections.add(
          ReportSection(
            title: t('Dissociation', 'Disociación'),
            notes: [t('Left out: dissociation is locked. Unlock it to include it.', 'Omitido: la disociación está bloqueada. Desbloquéala para incluirla.')],
          ),
        );
      } else {
        final choices = ref.read(dxChoicesProvider(es));
        final entries = [
          for (final e in ref.read(dxEntriesProvider))
            if (!e.record.isPrivate && _in(e.sortTime) && (_who == null || (e.members.isEmpty ? _who!.contains(_system) : e.members.any(_who!.contains)))) e,
        ]..sort((a, b) => a.sortTime.compareTo(b.sortTime));
        final logged = {for (final e in entries) _d(e.sortTime.toLocal())};
        final exp = <String, (int, String)>{};
        for (final e in entries) {
          for (final k in e.experiences) {
            exp[k] = ((exp[k]?.$1 ?? 0) + 1, dxLabel(k, choices, snapshot: e.labels, es: es));
          }
        }
        String intensity(DxEntry e) {
          if (e.intensity == null) return '-';
          final steps = dxScaleSteps(e.scale ?? settings.scale, es, settings.customScale);
          return steps.isEmpty ? '${e.intensity}' : '${e.intensity! + 1} / ${steps.length}';
        }

        final rated = [
          for (final e in entries)
            if (e.intensity != null && dxScaleSteps(e.scale ?? settings.scale, es, settings.customScale).length > 1)
              e.intensity! / (dxScaleSteps(e.scale ?? settings.scale, es, settings.customScale).length - 1),
        ];
        final total = entries.fold(Duration.zero, (a, e) => a + (e.durationAt(now) ?? Duration.zero));
        final ranked = exp.values.toList()..sort((a, b) => b.$1.compareTo(a.$1));
        sections.add(
          ReportSection(
            title: t('Dissociation', 'Disociación'),
            logged: logged,
            facts: [
              (t('Days with dissociation', 'Días con disociación'), loggedOf(logged)),
              (t('Episodes', 'Episodios'), '${entries.length}'),
              if (rated.isNotEmpty) (t('Average intensity', 'Intensidad media'), pct(rated.reduce((a, b) => a + b) / rated.length)),
              if (total > Duration.zero) (t('Time recorded', 'Tiempo registrado'), dur(total)),
            ],
            tables: [
              if (ranked.isNotEmpty)
                ReportTable(
                  [t('Experience', 'Experiencia'), t('Times', 'Veces')],
                  [
                    for (final r in ranked.take(12)) [r.$2, '${r.$1}'],
                  ],
                  caption: t('Most logged experiences', 'Experiencias más registradas'),
                  flex: const [3, 1],
                ),
              if (entries.isNotEmpty)
                ReportTable(
                  [t('When', 'Cuándo'), t('Length', 'Duración'), t('Intensity', 'Intensidad'), t('Experiences', 'Experiencias')],
                  [
                    for (final e in entries)
                      [
                        '${short.format(e.sortTime.toLocal())} ${time.format(e.sortTime.toLocal())}',
                        e.durationAt(now) == null ? '-' : dur(e.durationAt(now)!),
                        intensity(e),
                        [for (final k in e.experiences) dxLabel(k, choices, snapshot: e.labels, es: es)].join(', '),
                      ],
                  ],
                  caption: t('Episodes', 'Episodios'),
                  flex: const [2, 1.5, 1.5, 5],
                ),
            ],
            notes: [
              if (entries.isEmpty) t('No dissociation logged in this period.', 'No hay disociación registrada en este periodo.'),
              t('Private entries are never included.', 'Las entradas privadas nunca se incluyen.'),
            ],
          ),
        );
      }
    }

    if (_parts.contains(ReportPart.patterns)) {
      final days = ref.read(crossPatternDaysProvider(to));
      final patterns = days == null ? const <CrossPattern>[] : findCrossPatterns(days);
      sections.add(
        ReportSection(
          title: t('Patterns across trackers', 'Patrones entre registros'),
          notes: [
            for (final p in patterns) crossPatternSentence(context, p, p.subject == null ? null : who(p.subject)),
            if (patterns.isEmpty) t('Nothing stood out.', 'No destacó nada.'),
            t(
              'From the $crossPatternDays days ending ${date.format(to)}, across the whole system. These show what tended to happen together, not what caused what.',
              'De los $crossPatternDays días hasta el ${date.format(to)}, de todo el sistema. Muestran lo que tendió a ocurrir junto, no qué causó qué.',
            ),
          ],
        ),
      );
    }

    final scope = _who == null
        ? t('All headmates and whole-system entries', 'Todos los headmates y entradas de todo el sistema')
        : [
            for (final id in _who!) id == _system ? t('Whole system', 'Todo el sistema') : who(id),
          ].join(', ');
    return ReportDoc(
      title: t('Prism summary for a clinician', 'Resumen de Prism para profesionales'),
      subtitle: [
        '${t('Period', 'Periodo')}: ${date.format(from)} - ${date.format(to)} ($periodDays ${t('days', 'días')})',
        '${t('Includes', 'Incluye')}: $scope',
        '${t('Generated', 'Generado')}: ${date.format(now)} ${time.format(now)}',
      ],
      from: from,
      to: to,
      sections: sections,
      disclaimer: t(
        'Everything here was recorded by the user in Prism. These are self-reported observations, not diagnoses or measurements. Days without entries mean nothing was logged, not that nothing happened.',
        'Todo lo que aparece aquí lo registró la persona usuaria en Prism. Son observaciones propias, no diagnósticos ni mediciones. Un día sin entradas significa que no se registró nada, no que no ocurriera nada.',
      ),
      loggedLabel: t('Logged', 'Registrado'),
      notLoggedLabel: t('Nothing logged', 'Sin registro'),
    );
  }

  bool _healthIncluded(TrackerRecord r) {
    final w = _who;
    if (w == null) return true;
    final a = Attribution.of(r);
    if (a.scope != HealthScope.members) return w.contains(_system);
    return a.subjects.any(w.contains);
  }

  String _healthWho(TrackerRecord r, String Function(String?) who) {
    final a = Attribution.of(r);
    if (a.scope == HealthScope.system) return who(null);
    if (a.scope == HealthScope.unsure || a.subjects.isEmpty) return '?';
    return a.subjects.map(who).join(', ');
  }

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final es = Localizations.localeOf(context).languageCode == 'es';
    try {
      final bytes = await buildClinicianPdf(_build(context));
      final name = 'prism-summary-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf';
      var done = false;
      if (share && !kIsWeb) {
        try {
          final dir = await getTemporaryDirectory();
          final f = File(p.join(dir.path, name));
          await f.writeAsBytes(bytes);
          await SharePlus.instance.share(
            ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')], subject: es ? 'Resumen de Prism' : 'Prism summary'),
          );
          done = true;
        } catch (_) {}
      }
      if (!done) {
        done = await savePdfBytes(ref, bytes, name);
        if (mounted) {
          PrismToast.show(
            context,
            message: done ? (es ? 'PDF guardado' : 'PDF saved') : (es ? 'No se pudo guardar el PDF' : 'Couldn’t save the PDF'),
            icon: done ? PhosphorIcons.check() : null,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = [
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m,
    ]..sort((a, b) => memberLabel(a, preferDisplayName: prefer).toLowerCase().compareTo(memberLabel(b, preferDisplayName: prefer).toLowerCase()));
    final locked = ref.watch(dxSettingsProvider).lock;
    // Keep the sources warm so the PDF has everything when it's built.
    ref.watch(allSleepSessionsProvider);
    ref.watch(fsSourceProvider);
    ref.watch(moodEntriesProvider);
    ref.watch(visibleHealthRecordsProvider);
    final (from, to) = _range;
    final date = DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag());

    String partLabel(ReportPart x) => switch (x) {
      ReportPart.sleep => tr(context, 'Sleep', 'Sueño'),
      ReportPart.fronting => tr(context, 'Fronting time and changes', 'Tiempo y cambios de frente'),
      ReportPart.mood => tr(context, 'Mood and emotions', 'Ánimo y emociones'),
      ReportPart.health => tr(context, 'Health symptoms', 'Síntomas de salud'),
      ReportPart.dissociation => tr(context, 'Dissociation', 'Disociación'),
      ReportPart.patterns => tr(context, 'Patterns across trackers', 'Patrones entre registros'),
    };

    void toggleWho(String id) => setState(() {
      final next = {...?_who};
      next.contains(id) ? next.remove(id) : next.add(id);
      _who = next.isEmpty ? null : next;
    });

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Summary for a clinician', 'Resumen para profesionales')),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  controller: widget.scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    Text(
                      tr(
                        context,
                        'A PDF to bring to a therapist or doctor. Pick exactly what goes in; nothing is sent anywhere until you share it.',
                        'Un PDF para llevar a terapia o a consulta. Elige exactamente qué incluye; no se envía nada hasta que lo compartas.',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    HealthFormLabel(tr(context, 'Dates', 'Fechas')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in const [14, 30, 90, 180])
                          PrismChip(
                            label: tr(context, '$d days', '$d días'),
                            selected: _custom == null && _days == d,
                            onTap: () => setState(() {
                              _custom = null;
                              _days = d;
                            }),
                          ),
                        PrismChip(
                          label: _custom == null ? tr(context, 'Custom…', 'Personalizado…') : '${date.format(from)} - ${date.format(to)}',
                          selected: _custom != null,
                          onTap: _pickCustom,
                        ),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Headmates', 'Headmates')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(label: tr(context, 'Everyone', 'Todos'), selected: _who == null, onTap: () => setState(() => _who = null)),
                        for (final m in members)
                          PrismChip(
                            label: memberLabel(m, preferDisplayName: prefer),
                            selected: _who?.contains(m.id) ?? false,
                            onTap: () => toggleWho(m.id),
                          ),
                        PrismChip(
                          label: tr(context, 'Whole system', 'Todo el sistema'),
                          selected: _who?.contains(_system) ?? false,
                          onTap: () => toggleWho(_system),
                        ),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Sections', 'Secciones')),
                    PrismSurface(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final x in ReportPart.values)
                            PrismCheckboxRow(
                              title: Text(partLabel(x)),
                              subtitle: x == ReportPart.dissociation && locked
                                  ? Text(tr(context, 'Locked, so it will be left out', 'Bloqueada, así que se omitirá'))
                                  : x == ReportPart.dissociation
                                  ? Text(tr(context, 'Private entries are never included', 'Las entradas privadas nunca se incluyen'))
                                  : x == ReportPart.health
                                  ? Text(tr(context, 'Only check-ins you can see right now', 'Solo registros que puedes ver ahora'))
                                  : x == ReportPart.patterns
                                  ? Text(tr(context, 'Whole system, last $crossPatternDays days', 'Todo el sistema, últimos $crossPatternDays días'))
                                  : null,
                              value: _parts.contains(x),
                              onChanged: (v) => setState(() => v == true ? _parts.add(x) : _parts.remove(x)),
                              dense: true,
                            ),
                          PrismCheckboxRow(
                            title: Text(tr(context, 'Use headmate names', 'Usar nombres de headmates')),
                            subtitle: Text(tr(context, 'Off: shown as Headmate A, B…', 'Desactivado: se muestran como Headmate A, B…')),
                            value: _names,
                            onChanged: (v) => setState(() => _names = v == true),
                            dense: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: PrismButton(
                            label: tr(context, 'Save PDF', 'Guardar PDF'),
                            icon: PhosphorIcons.downloadSimple(),
                            expanded: true,
                            enabled: !_busy && _parts.isNotEmpty,
                            onPressed: () => _export(share: false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: PrismButton(
                            label: tr(context, 'Share PDF', 'Compartir PDF'),
                            icon: PhosphorIcons.export(),
                            tone: PrismButtonTone.filled,
                            expanded: true,
                            enabled: !_busy && _parts.isNotEmpty,
                            onPressed: () => _export(share: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
