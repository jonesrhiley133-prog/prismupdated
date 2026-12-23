import 'package:intl/intl.dart';

import 'package:prism_plurality/features/health/health_model.dart' show healthViewerProvider;
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/safety_plan/safety_plan.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';

/// A day's therapy diary card (DBT-style).
const diaryCardKind = 'therapy.diary';

/// Something to bring up in therapy, or homework from a session.
const therapyItemKind = 'therapy.item';

/// Extra rows the person added to their card.
const therapySettingsKind = 'therapy.settings';

typedef _Row = (String key, String en, String es);

const _urges = <_Row>[
  ('selfHarm', 'Self-harm', 'Autolesión'),
  ('suicidal', 'Suicidal thoughts', 'Pensamientos suicidas'),
  ('substance', 'Alcohol or drugs', 'Alcohol o drogas'),
  ('food', 'Restricting or bingeing', 'Restringir o atracones'),
  ('isolate', 'Isolating', 'Aislarse'),
  ('lashOut', 'Lashing out', 'Explotar con otros'),
];

const _emotions = <_Row>[
  ('sad', 'Sadness', 'Tristeza'),
  ('anxious', 'Anxiety', 'Ansiedad'),
  ('anger', 'Anger', 'Enfado'),
  ('shame', 'Shame', 'Vergüenza'),
  ('guilt', 'Guilt', 'Culpa'),
  ('lonely', 'Loneliness', 'Soledad'),
  ('numb', 'Numbness', 'Entumecimiento'),
  ('joy', 'Joy', 'Alegría'),
];

const _skillGroups = <(String, String, List<_Row>)>[
  ('Mindfulness', 'Mindfulness', [
    ('wiseMind', 'Wise mind', 'Mente sabia'),
    ('observe', 'Observe', 'Observar'),
    ('describe', 'Describe', 'Describir'),
    ('participate', 'Participate', 'Participar'),
  ]),
  ('Distress tolerance', 'Tolerancia al malestar', [
    ('tipp', 'TIPP', 'TIP'),
    ('stop', 'STOP', 'PARA'),
    ('selfSoothe', 'Self-soothe', 'Autocalmarse'),
    ('distract', 'Distract', 'Distraerse'),
    ('acceptance', 'Radical acceptance', 'Aceptación radical'),
  ]),
  ('Emotion regulation', 'Regulación emocional', [
    ('checkFacts', 'Check the facts', 'Comprobar los hechos'),
    ('opposite', 'Opposite action', 'Acción opuesta'),
    ('please', 'PLEASE', 'Cuidar el cuerpo'),
    ('positive', 'Pleasant activities', 'Actividades agradables'),
  ]),
  ('Interpersonal', 'Interpersonal', [
    ('dearMan', 'DEAR MAN', 'DEAR MAN'),
    ('give', 'GIVE', 'DAR'),
    ('fast', 'FAST', 'FAST'),
  ]),
  ('Grounding & inner work', 'Anclaje y trabajo interno', [
    ('grounding', '5-4-3-2-1', '5-4-3-2-1'),
    ('safePlace', 'Safe place', 'Lugar seguro'),
    ('innerTalk', 'Talked inside', 'Hablar por dentro'),
    ('journal', 'Wrote it down', 'Escribirlo'),
  ]),
];

String _label(BuildContext c, String key, List<_Row> rows) {
  for (final (k, en, es) in rows) {
    if (k == key) return tr(c, en, es);
  }
  return key.startsWith('c:') ? key.substring(2) : key;
}

List<_Row> get _allSkills => [for (final g in _skillGroups) ...g.$3];

class DiaryCard {
  const DiaryCard(this.record);
  final TrackerRecord record;
  DateTime get day {
    final t = (record.occurredAt ?? record.createdAt).toLocal();
    return DateTime(t.year, t.month, t.day);
  }

  Map<String, int> _ratings(String k) => {
    for (final e in ((record.fields[k] as Map?) ?? const {}).entries)
      if (e.value is num) '${e.key}': (e.value as num).toInt(),
  };
  Map<String, int> get urges => _ratings('urges');
  Map<String, int> get emotions => _ratings('emotions');
  Set<String> get acted => {...record.strings('acted')};
  Set<String> get skills => {...record.strings('skills')};
  int? get skillsHelped => record.integer('skillsHelp');
  String? get note => record.body?.trim().isEmpty ?? true ? null : record.body!.trim();
}

class TherapyItem {
  const TherapyItem(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get text => record.title;
  bool get homework => record.str('type') == 'homework';
  bool get done => record.flag('done');
  String? get apptId => record.str('apptId');
}

class TherapySettings {
  const TherapySettings(this.record);
  final TrackerRecord? record;
  List<String> get extraUrges => record?.strings('urges') ?? const [];
  List<String> get extraEmotions => record?.strings('emotions') ?? const [];
  List<String> get extraSkills => record?.strings('skills') ?? const [];
  Set<String> get hidden => {...?record?.strings('hidden')};
}

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const <TrackerRecord>[];

final diaryCardsProvider = Provider<List<DiaryCard>>(
  (ref) => [for (final r in _kind(ref, diaryCardKind)) DiaryCard(r)]..sort((a, b) => b.day.compareTo(a.day)),
);
final therapyItemsProvider = Provider<List<TherapyItem>>(
  (ref) => [for (final r in _kind(ref, therapyItemKind)) TherapyItem(r)]
    ..sort((a, b) => a.record.createdAt.compareTo(b.record.createdAt)),
);
final therapySettingsProvider = Provider<TherapySettings>((ref) => TherapySettings(_kind(ref, therapySettingsKind).firstOrNull));

/// The rows on the card: built-ins that aren't hidden, then the person's own.
List<_Row> _urgeRows(TherapySettings s) => [
  for (final r in _urges)
    if (!s.hidden.contains(r.$1)) r,
  for (final x in s.extraUrges) ('c:$x', x, x),
];
List<_Row> _emotionRows(TherapySettings s) => [
  for (final r in _emotions)
    if (!s.hidden.contains(r.$1)) r,
  for (final x in s.extraEmotions) ('c:$x', x, x),
];

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

/// The next therapy or psychiatry appointment, if any.
Appointment? nextTherapyAppointment(List<Appointment> all) => [
  for (final a in all)
    if (a.isUpcoming && (a.type == ApptType.therapy || a.type == ApptType.psychiatry)) a,
].firstOrNull;

// ───────────────────────────── Page ─────────────────────────────

/// The Therapy section of Health: the diary card, a week at a glance, what
/// to bring up next session and homework.
class HealthTherapyPage extends ConsumerStatefulWidget {
  const HealthTherapyPage({super.key});
  @override
  ConsumerState<HealthTherapyPage> createState() => _HealthTherapyPageState();
}

class _HealthTherapyPageState extends ConsumerState<HealthTherapyPage> {
  int _weekOffset = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cards = ref.watch(diaryCardsProvider);
    final settings = ref.watch(therapySettingsProvider);
    final names = ref.watch(memberNameMapProvider);
    final today = _d(DateTime.now());
    final todays = cards.where((c) => c.day == today).toList();
    final items = ref.watch(therapyItemsProvider);
    final next = nextTherapyAppointment(ref.watch(appointmentsProvider));

    // The week shown in the grid.
    final end = DateTime(today.year, today.month, today.day - 7 * _weekOffset);
    final week = [for (var i = 6; i >= 0; i--) DateTime(end.year, end.month, end.day - i)];
    final byDay = <DateTime, List<DiaryCard>>{};
    for (final c in cards) {
      byDay.putIfAbsent(c.day, () => []).add(c);
    }
    int? peak(DateTime d, String key, bool urge) {
      int? best;
      for (final c in byDay[d] ?? const <DiaryCard>[]) {
        final v = (urge ? c.urges : c.emotions)[key];
        if (v != null && (best == null || v > best)) best = v;
      }
      return best;
    }

    final rows = <(String, String, bool)>[
      for (final r in _urgeRows(settings))
        if (week.any((d) => peak(d, r.$1, true) != null)) (r.$1, tr(context, r.$2, r.$3), true),
      for (final r in _emotionRows(settings))
        if (week.any((d) => peak(d, r.$1, false) != null)) (r.$1, tr(context, r.$2, r.$3), false),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HubCard(
          title: tr(context, 'Diary card', 'Tarjeta diaria'),
          icon: PhosphorIcons.notebook(),
          trailing: PrismIconButton(
            icon: PhosphorIcons.slidersHorizontal(),
            tooltip: tr(context, 'Customize the card', 'Personalizar la tarjeta'),
            size: 36,
            onPressed: () => showDiaryCustomize(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                todays.isEmpty
                    ? tr(context, 'Rate today\'s urges and emotions from 0 to 5 and note the skills you used. It takes about a minute.', 'Puntúa de 0 a 5 los impulsos y emociones de hoy y anota las habilidades que usaste. Lleva un minuto.')
                    : tr(context, 'Today\'s card is filled in.', 'La tarjeta de hoy está rellenada.'),
                style: theme.textTheme.bodyMedium,
              ),
              for (final c in todays) ...[
                const SizedBox(height: 10),
                HubInset(
                  onTap: () => showDiaryCard(context, existing: c),
                  child: _CardSummary(card: c, who: c.record.memberId == null ? null : names[c.record.memberId]),
                ),
              ],
              const SizedBox(height: 10),
              PrismButton(
                label: todays.isEmpty ? tr(context, 'Fill in today\'s card', 'Rellenar la tarjeta de hoy') : tr(context, 'Add another for today', 'Añadir otra para hoy'),
                icon: PhosphorIcons.pencilSimpleLine(),
                tone: todays.isEmpty ? PrismButtonTone.filled : PrismButtonTone.outlined,
                expanded: true,
                onPressed: () => showDiaryCard(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: tr(context, 'Week at a glance', 'La semana'),
          icon: PhosphorIcons.gridFour(),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrismIconButton(icon: PhosphorIcons.caretLeft(), tooltip: tr(context, 'Previous week', 'Semana anterior'), size: 34, onPressed: () => setState(() => _weekOffset++)),
              PrismIconButton(
                icon: PhosphorIcons.caretRight(),
                tooltip: tr(context, 'Next week', 'Semana siguiente'),
                size: 34,
                enabled: _weekOffset > 0,
                onPressed: () => setState(() => _weekOffset--),
              ),
            ],
          ),
          child: SectionSwitcher(
            id: _weekOffset,
            child: rows.isEmpty
                ? Text(
                    tr(context, 'Nothing rated this week yet.', 'Aún no hay puntuaciones esta semana.'),
                    style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  )
                : _WeekGrid(
                    week: week,
                    rows: rows,
                    value: (d, r) => peak(d, r.$1, r.$3),
                    acted: (d, key) => (byDay[d] ?? const <DiaryCard>[]).any((c) => c.acted.contains(key)),
                    skills: (d) => {for (final c in byDay[d] ?? const <DiaryCard>[]) ...c.skills}.length,
                    onDay: (d) {
                      final c = byDay[d]?.firstOrNull;
                      if (c != null) {
                        showDiaryCard(context, existing: c);
                      } else if (!d.isAfter(today)) {
                        showDiaryCard(context, day: d);
                      }
                    },
                  ),
          ),
        ),
        const SizedBox(height: 12),
        _ItemsCard(
          homework: false,
          items: [for (final i in items) if (!i.homework) i],
          next: next,
        ),
        const SizedBox(height: 12),
        _ItemsCard(
          homework: true,
          items: [for (final i in items) if (i.homework) i],
          next: null,
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            context,
            'Your diary card is private. Bring it to sessions or share it with the clinician summary if you choose.',
            'Tu tarjeta diaria es privada. Llévala a las sesiones o compártela con el resumen para profesionales si quieres.',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _CardSummary extends StatelessWidget {
  const _CardSummary({required this.card, this.who});
  final DiaryCard card;
  final String? who;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    String top(Map<String, int> m, List<_Row> rows) {
      final e = (m.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value))).take(2);
      return e.map((x) => '${_label(context, x.key, rows)} ${x.value}').join(', ');
    }

    final u = top(card.urges, _urges), em = top(card.emotions, _emotions);
    return Row(
      children: [
        HubIconBadge(PhosphorIcons.notebook(), size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [if (em.isNotEmpty) em, if (u.isNotEmpty) u].join(' · ').ifEmpty(tr(context, 'All rated 0', 'Todo en 0')),
                style: theme.textTheme.titleSmall,
              ),
              Text(
                [
                  tr(context, '${card.skills.length} skills', '${card.skills.length} habilidades'),
                  ?who,
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Icon(PhosphorIcons.caretRight(), size: 16),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.week, required this.rows, required this.value, required this.acted, required this.skills, required this.onDay});
  final List<DateTime> week;
  final List<(String, String, bool)> rows;
  final int? Function(DateTime, (String, String, bool)) value;
  final bool Function(DateTime, String) acted;
  final int Function(DateTime) skills;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    const labelW = 104.0;
    Widget cell(DateTime d, Widget child, {Color? color, String? semantics}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          label: semantics,
          button: true,
          child: Material(
            color: color ?? lookFillOf(context, cs.surfaceContainerHigh.withValues(alpha: 0.6)),
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onDay(d),
              child: SizedBox(height: 28, child: Center(child: child)),
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: labelW),
            for (final d in week)
              Expanded(
                child: Text(
                  DateFormat.E(context.dateLocale).format(d).substring(0, 1),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final r in rows)
          Row(
            children: [
              SizedBox(
                width: labelW,
                child: Text(r.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium),
              ),
              for (final d in week)
                () {
                  final v = value(d, r);
                  final tint = r.$3 ? cs.error : cs.primary;
                  final did = r.$3 && acted(d, r.$1);
                  return cell(
                    d,
                    v == null
                        ? const SizedBox.shrink()
                        : Text(
                            did ? '$v!' : '$v',
                            style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: v >= 4 ? Colors.white : cs.onSurface),
                          ),
                    color: v == null ? null : tint.withValues(alpha: 0.12 + v * 0.16),
                    semantics: '${r.$2}, ${DateFormat.MMMEd(context.dateLocale).format(d)}: ${v ?? '-'}',
                  );
                }(),
            ],
          ),
        const SizedBox(height: 2),
        Row(
          children: [
            SizedBox(width: labelW, child: Text(tr(context, 'Skills used', 'Habilidades'), style: theme.textTheme.labelMedium)),
            for (final d in week)
              () {
                final n = skills(d);
                return cell(
                  d,
                  n == 0 ? const SizedBox.shrink() : Text('$n', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                  color: n == 0 ? null : cs.tertiary.withValues(alpha: 0.25),
                );
              }(),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr(context, 'Highest rating each day. "!" means acted on the urge.', 'Puntuación más alta del día. "!" significa que se actuó sobre el impulso.'),
          style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ItemsCard extends ConsumerStatefulWidget {
  const _ItemsCard({required this.homework, required this.items, required this.next});
  final bool homework;
  final List<TherapyItem> items;
  final Appointment? next;
  @override
  ConsumerState<_ItemsCard> createState() => _ItemsCardState();
}

class _ItemsCardState extends ConsumerState<_ItemsCard> {
  final _add = TextEditingController();
  bool _showDone = false;

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final t = _add.text.trim();
    if (t.isEmpty) return;
    _add.clear();
    await ref.read(trackerNotifierProvider.notifier).create(
      kind: therapyItemKind,
      title: t,
      fields: {'type': widget.homework ? 'homework' : 'topic'},
      memberId: ref.read(healthViewerProvider),
      isPrivate: true,
    );
  }

  Future<void> _sendToAppointment(Appointment a, List<TherapyItem> open) async {
    final toSend = [for (final i in open) if (i.apptId != a.id) i];
    if (toSend.isEmpty) return;
    final have = {...a.toDiscuss};
    await ref.read(healthHubActionsProvider).patch(a.record, {
      'discuss': [...a.toDiscuss, for (final i in toSend) if (!have.contains(i.text)) i.text],
    });
    final n = ref.read(trackerNotifierProvider.notifier);
    for (final i in toSend) {
      await n.save(i.record.withFields({'apptId': a.id}));
    }
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Added to "${a.title}"', 'Añadido a "${a.title}"'),
        icon: PhosphorIcons.check(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final open = [for (final i in widget.items) if (!i.done) i];
    final done = [for (final i in widget.items) if (i.done) i].reversed.toList();
    final next = widget.next;
    final n = ref.read(trackerNotifierProvider.notifier);
    Widget row(TherapyItem i) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: HubInset(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: () => n.save(i.record.withFields({'done': !i.done})),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                i.done ? Icons.check_circle : Icons.radio_button_unchecked,
                key: ValueKey(i.done),
                size: 22,
                color: i.done ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                i.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  decoration: i.done ? TextDecoration.lineThrough : null,
                  color: i.done ? cs.onSurfaceVariant : null,
                ),
              ),
            ),
            if (!i.done && i.apptId != null && i.apptId == next?.id) Icon(PhosphorIcons.calendarCheck(), size: 16, color: cs.primary),
            PrismIconButton(icon: Icons.close, tooltip: tr(context, 'Delete', 'Borrar'), size: 32, onPressed: () => n.delete(i.id)),
          ],
        ),
      ),
    );
    return HubCard(
      title: widget.homework ? tr(context, 'Homework', 'Tareas') : tr(context, 'Bring up next session', 'Para la próxima sesión'),
      icon: widget.homework ? PhosphorIcons.listChecks() : PhosphorIcons.chatsCircle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (open.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.homework
                    ? tr(context, 'Practice or tasks from your sessions go here.', 'Aquí van las prácticas o tareas de tus sesiones.')
                    : tr(context, 'Jot things down as they come up, so whoever is at the session remembers them.', 'Apunta cosas cuando surjan, para que quien esté en la sesión las recuerde.'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          for (final i in open) row(i),
          Row(
            children: [
              Expanded(
                child: PrismTextField(
                  controller: _add,
                  hintText: widget.homework ? tr(context, 'Add homework', 'Añadir tarea') : tr(context, 'Add something to bring up', 'Añadir un tema'),
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _create(),
                ),
              ),
              const SizedBox(width: 6),
              PrismIconButton(icon: Icons.add, tooltip: tr(context, 'Add', 'Añadir'), size: 40, onPressed: _create),
            ],
          ),
          if (!widget.homework && next != null && open.any((i) => i.apptId != next.id)) ...[
            const SizedBox(height: 10),
            PrismButton(
              label: tr(context, 'Add to ${next.title} (${DateFormat.MMMd(context.dateLocale).format(next.start)})', 'Añadir a ${next.title} (${DateFormat.MMMd(context.dateLocale).format(next.start)})'),
              icon: PhosphorIcons.calendarPlus(),
              expanded: true,
              onPressed: () => _sendToAppointment(next, open),
            ),
          ],
          if (done.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(
                label: _showDone ? tr(context, 'Hide done', 'Ocultar hechas') : tr(context, 'Show done (${done.length})', 'Ver hechas (${done.length})'),
                tone: PrismButtonTone.subtle,
                density: PrismControlDensity.compact,
                onPressed: () => setState(() => _showDone = !_showDone),
              ),
            ),
            PrismReveal(
              open: _showDone,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final i in done.take(20)) row(i)]),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────── Editor ─────────────────────────────

Future<void> showDiaryCard(BuildContext context, {DiaryCard? existing, DateTime? day}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DiaryEditor(scroll: scroll, existing: existing, day: day),
);

class _DiaryEditor extends ConsumerStatefulWidget {
  const _DiaryEditor({required this.scroll, this.existing, this.day});
  final ScrollController scroll;
  final DiaryCard? existing;
  final DateTime? day;
  @override
  ConsumerState<_DiaryEditor> createState() => _DiaryEditorState();
}

class _DiaryEditorState extends ConsumerState<_DiaryEditor> {
  late DateTime _day = widget.existing?.day ?? _d(widget.day ?? DateTime.now());
  late final Map<String, int> _urges = {...?widget.existing?.urges};
  late final Map<String, int> _emotions = {...?widget.existing?.emotions};
  late final Set<String> _acted = {...?widget.existing?.acted};
  late final Set<String> _skills = {...?widget.existing?.skills};
  late int? _helped = widget.existing?.skillsHelped;
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  bool _bringUp = false;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final fields = <String, Object?>{
      'urges': _urges,
      'emotions': _emotions,
      'acted': [..._acted],
      'skills': [..._skills],
      'skillsHelp': _helped,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    final at = DateTime(_day.year, _day.month, _day.day, 12);
    final e = widget.existing;
    if (e == null) {
      await n.create(kind: diaryCardKind, body: _note.text.trim(), fields: fields, occurredAt: at, memberId: ref.read(healthViewerProvider), isPrivate: true);
    } else {
      await n.save(e.record.copyWith(body: _note.text.trim(), occurredAt: at).withFields(fields));
    }
    if (_bringUp && _note.text.trim().isNotEmpty) {
      await n.create(kind: therapyItemKind, title: _note.text.trim(), fields: {'type': 'topic'}, memberId: ref.read(healthViewerProvider), isPrivate: true);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null) return;
    final ok = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Delete this card?', '¿Borrar esta tarjeta?'),
      confirmLabel: tr(context, 'Delete', 'Borrar'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(trackerNotifierProvider.notifier).delete(e.record.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final settings = ref.watch(therapySettingsProvider);
    final today = _d(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final suicidalHigh = (_urges['suicidal'] ?? 0) >= 3 || (_urges['selfHarm'] ?? 0) >= 3;
    final skillRows = [
      for (final g in _skillGroups) (tr(context, g.$1, g.$2), [for (final r in g.$3) if (!settings.hidden.contains(r.$1)) r]),
      if (settings.extraSkills.isNotEmpty) (tr(context, 'Your skills', 'Tus habilidades'), [for (final x in settings.extraSkills) ('c:$x', x, x)]),
    ];

    Widget ratingRow(_Row r, Map<String, int> map, {bool urge = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(tr(context, r.$2, r.$3), style: theme.textTheme.titleSmall)),
                if (urge && (map[r.$1] ?? 0) > 0)
                  PrismChip(
                    label: tr(context, 'Acted on it', 'Actué'),
                    selected: _acted.contains(r.$1),
                    onTap: () => setState(() => _acted.contains(r.$1) ? _acted.remove(r.$1) : _acted.add(r.$1)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            DiaryRating(
              value: map[r.$1],
              color: urge ? cs.error : cs.primary,
              label: tr(context, r.$2, r.$3),
              onChanged: (v) => setState(() {
                if (v == null) {
                  map.remove(r.$1);
                  _acted.remove(r.$1);
                } else {
                  map[r.$1] = v;
                }
              }),
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: tr(context, 'Diary card', 'Tarjeta diaria'), canSave: !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        PrismChip(label: tr(context, 'Today', 'Hoy'), selected: _day == today, onTap: () => setState(() => _day = today)),
                        PrismChip(label: tr(context, 'Yesterday', 'Ayer'), selected: _day == yesterday, onTap: () => setState(() => _day = yesterday)),
                        PrismChip(
                          label: _day == today || _day == yesterday ? tr(context, 'Another day', 'Otro día') : DateFormat.MMMEd(context.dateLocale).format(_day),
                          selected: _day != today && _day != yesterday,
                          onTap: () async {
                            final d = await showPrismDatePicker(context: context, initialDate: _day, firstDate: DateTime(2000), lastDate: today);
                            if (d != null) setState(() => _day = _d(d));
                          },
                        ),
                      ],
                    ),
                    HealthFormLabel(tr(context, 'Urges (0 = none, 5 = strongest)', 'Impulsos (0 = nada, 5 = máximo)')),
                    for (final r in _urgeRows(settings)) ratingRow(r, _urges, urge: true),
                    PrismReveal(
                      open: suicidalHigh,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: HubCard(
                          icon: Icons.spa_outlined,
                          title: tr(context, 'That sounds really hard', 'Eso suena muy duro'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                tr(
                                  context,
                                  'Your grounding & support plan is one tap away. If you might be in danger, call your local emergency number.',
                                  'Tu plan de anclaje y apoyo está a un toque. Si puedes estar en peligro, llama al número de emergencias local.',
                                ),
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                              PrismButton(
                                label: tr(context, 'Open grounding & support', 'Abrir anclaje y apoyo'),
                                icon: Icons.spa_outlined,
                                onPressed: () => openSafetyPlans(context, memberId: ref.read(healthViewerProvider)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    HealthFormLabel(tr(context, 'Emotions', 'Emociones')),
                    for (final r in _emotionRows(settings)) ratingRow(r, _emotions),
                    HealthFormLabel(tr(context, 'Skills used', 'Habilidades usadas'), optional: true),
                    for (final (title, rows) in skillRows)
                      if (rows.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 6),
                          child: Text(title, style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final r in rows)
                              PrismChip(
                                label: tr(context, r.$2, r.$3),
                                selected: _skills.contains(r.$1),
                                onTap: () => setState(() => _skills.contains(r.$1) ? _skills.remove(r.$1) : _skills.add(r.$1)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                    HealthFormLabel(tr(context, 'How much did skills help?', '¿Cuánto ayudaron las habilidades?'), optional: true),
                    DiaryRating(value: _helped, color: cs.tertiary, label: tr(context, 'Skills helped', 'Ayuda de habilidades'), onChanged: (v) => setState(() => _helped = v)),
                    HealthFormLabel(tr(context, 'Notes', 'Notas'), optional: true),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'What happened, what helped, what didn\'t', 'Qué pasó, qué ayudó, qué no'),
                      minLines: 3,
                      maxLines: 8,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_note.text.trim().isNotEmpty)
                      PrismSwitchRow(
                        title: tr(context, 'Bring this up next session', 'Hablarlo en la próxima sesión'),
                        value: _bringUp,
                        onChanged: (v) => setState(() => _bringUp = v),
                        padding: const EdgeInsets.only(top: 8),
                      ),
                    if (widget.existing != null) ...[
                      const SizedBox(height: 16),
                      PrismButton(
                        label: tr(context, 'Delete this card', 'Borrar esta tarjeta'),
                        icon: Icons.delete_outline,
                        tone: PrismButtonTone.outlined,
                        expanded: true,
                        onPressed: _delete,
                      ),
                    ],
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

/// A 0–5 rating as six round buttons. Tapping the chosen one clears it.
class DiaryRating extends StatelessWidget {
  const DiaryRating({super.key, required this.value, required this.onChanged, required this.color, required this.label});
  final int? value;
  final ValueChanged<int?> onChanged;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      children: [
        for (var i = 0; i <= 5; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                label: '$label $i',
                selected: value == i,
                button: true,
                child: Material(
                  color: value == i ? color : (value != null && i < value! ? color.withValues(alpha: 0.18) : cs.surfaceContainerHighest.withValues(alpha: 0.7)),
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => onChanged(value == i ? null : i),
                    child: SizedBox(
                      height: 34,
                      child: Center(
                        child: Text(
                          '$i',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: value == i ? Colors.white : cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────── Customize ─────────────────────────────

Future<void> showDiaryCustomize(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DiaryCustomize(scroll: scroll),
);

class _DiaryCustomize extends ConsumerStatefulWidget {
  const _DiaryCustomize({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_DiaryCustomize> createState() => _DiaryCustomizeState();
}

class _DiaryCustomizeState extends ConsumerState<_DiaryCustomize> {
  late final TherapySettings _s = ref.read(therapySettingsProvider);
  late final Set<String> _hidden = {..._s.hidden};
  late final _urgesC = TextEditingController(text: _s.extraUrges.join('\n'));
  late final _emotionsC = TextEditingController(text: _s.extraEmotions.join('\n'));
  late final _skillsC = TextEditingController(text: _s.extraSkills.join('\n'));
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_urgesC, _emotionsC, _skillsC]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => [
    for (final l in c.text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final fields = {'hidden': [..._hidden], 'urges': _lines(_urgesC), 'emotions': _lines(_emotionsC), 'skills': _lines(_skillsC)};
    final n = ref.read(trackerNotifierProvider.notifier);
    if (_s.record == null) {
      await n.create(kind: therapySettingsKind, fields: fields, isPrivate: true);
    } else {
      await n.save(_s.record!.withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget toggles(List<_Row> rows) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final r in rows)
          PrismChip(
            label: tr(context, r.$2, r.$3),
            selected: !_hidden.contains(r.$1),
            onTap: () => setState(() => _hidden.contains(r.$1) ? _hidden.remove(r.$1) : _hidden.add(r.$1)),
          ),
      ],
    );
    Widget extra(TextEditingController c) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PrismTextField(controller: c, hintText: tr(context, 'Your own, one per line', 'Las tuyas, una por línea'), minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences),
    );
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: tr(context, 'Customize the card', 'Personalizar la tarjeta'), canSave: !_saving, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    Text(
                      tr(context, 'Turn rows off, or add your own to match the card your therapist uses.', 'Desactiva filas o añade las tuyas para que coincida con la tarjeta de tu terapeuta.'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    HealthFormLabel(tr(context, 'Urges', 'Impulsos')),
                    toggles(_urges),
                    extra(_urgesC),
                    HealthFormLabel(tr(context, 'Emotions', 'Emociones')),
                    toggles(_emotions),
                    extra(_emotionsC),
                    HealthFormLabel(tr(context, 'Skills', 'Habilidades')),
                    toggles(_allSkills),
                    extra(_skillsC),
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
