import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:prism_plurality/features/school/hub/school_activities.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_links.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/utils/school.dart';
import 'package:prism_plurality/features/school/views/school_editors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ───────────────────────────── Live sessions ─────────────────────────────

/// Study timer modes.
enum StudyMode { pomodoro, timer, open }

/// Starts a live study session (a school.study record with `live`).
Future<void> startStudySession(BuildContext context, WidgetRef ref, {String? classId, StudyMode? mode}) async {
  final d = ref.read(schoolDataProvider);
  final s = ref.read(schoolSettingsProvider);
  var cls = classId;
  var m = mode ?? StudyMode.pomodoro;
  var minutes = 30;
  var go = false;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Start studying', 'Empezar a estudiar'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrackerLabel(tr(ctx, 'Timer', 'Temporizador')),
            Wrap(
              spacing: 6,
              children: [
                for (final (v, en, es) in const [
                  (StudyMode.pomodoro, 'Pomodoro', 'Pomodoro'),
                  (StudyMode.timer, 'Countdown', 'Cuenta atrás'),
                  (StudyMode.open, 'Stopwatch', 'Cronómetro'),
                ])
                  PrismChip(label: tr(ctx, en, es), selected: m == v, onTap: () => set(() => m = v)),
              ],
            ),
            if (m == StudyMode.timer) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final x in const [10, 15, 20, 30, 45, 60, 90])
                    PrismChip(label: '$x min', selected: minutes == x, onTap: () => set(() => minutes = x)),
                ],
              ),
            ],
            if (d.classes.isNotEmpty) ...[
              TrackerLabel(tr(ctx, 'For', 'Para')),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PrismChip(label: tr(ctx, 'General', 'General'), selected: cls == null, onTap: () => set(() => cls = null)),
                  for (final c in d.classes.where((c) => !c.flag('finished')))
                    PrismChip(label: c.title, selected: cls == c.id, onTap: () => set(() => cls = c.id)),
                ],
              ),
            ],
            const SizedBox(height: 16),
            PrismButton(
              label: tr(ctx, 'Start', 'Empezar'),
              icon: PhosphorIcons.play(),
              tone: PrismButtonTone.filled,
              onPressed: () {
                go = true;
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
  if (!go || !context.mounted) return;
  final me = ref.read(schoolActionsProvider).fronter();
  final p = s.prefsFor(me);
  final r = await ref.read(trackerNotifierProvider.notifier).create(
    kind: TrackerKind.schoolStudy,
    title: context.mounted ? tr(context, 'Study session', 'Sesión de estudio') : 'Study session',
    parentId: cls,
    occurredAt: DateTime.now(),
    memberId: me,
    fields: {
      'live': true,
      'mode': m.name,
      if (m == StudyMode.timer) 'target': minutes,
      if (m == StudyMode.pomodoro) ...{
        'work': p?.focusMinutes ?? s.pomodoroWork,
        'break': p?.breakMinutes ?? s.pomodoroBreak,
      },
      if (cls == null) ...ref.read(schoolActionsProvider).profileField(),
    },
  );
  if (context.mounted) openFocusMode(context, r.id);
}

Future<void> finishStudySession(BuildContext context, WidgetRef ref, TrackerRecord s) async {
  final now = DateTime.now();
  final done = s.copyWith(endedAt: now).withFields({
    'live': null,
    SchoolField.minutes: (now.difference(s.occurredAt ?? now).inSeconds / 60).ceil().clamp(1, 100000),
  });
  await ref.read(trackerNotifierProvider.notifier).save(done);
  if (context.mounted) await showStudyEditor(context, editing: done);
}

/// What the timer shows for a live session at [now].
(String label, String clock, double progress) studyClock(BuildContext c, SchoolSettings st, TrackerRecord s, DateTime now) {
  final start = s.occurredAt ?? now;
  final elapsed = now.difference(start);
  String fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, sec = d.inSeconds % 60;
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}' : '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  switch (s.str('mode')) {
    case 'timer':
      final target = Duration(minutes: s.integer('target') ?? 30);
      final left = target - elapsed;
      return left.isNegative
          ? (tr(c, 'Time is up', 'Se acabó el tiempo'), '+${fmt(-left)}', 1)
          : (tr(c, 'Countdown', 'Cuenta atrás'), fmt(left), elapsed.inSeconds / math.max(1, target.inSeconds));
    case 'open':
      return (tr(c, 'Studying', 'Estudiando'), fmt(elapsed), 0);
    default:
      final work = s.integer('work') ?? st.pomodoroWork;
      final brk = s.integer('break') ?? st.pomodoroBreak;
      final ph = pomodoroPhase(start, now, work: work, brk: brk, long: st.pomodoroLong, every: st.pomodoroEvery);
      final total = (ph.isBreak ? (ph.isLong ? st.pomodoroLong : brk) : work) * 60;
      return (
        ph.isBreak
            ? (ph.isLong ? tr(c, 'Long break', 'Descanso largo') : tr(c, 'Break', 'Descanso'))
            : tr(c, 'Focus · round ${ph.cycle}', 'Enfoque · ronda ${ph.cycle}'),
        fmt(ph.remaining),
        1 - ph.remaining.inSeconds / math.max(1, total),
      );
  }
}

void openFocusMode(BuildContext context, String sessionId) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => FocusModePage(sessionId: sessionId)),
);

/// Distraction-free full-screen timer.
class FocusModePage extends ConsumerStatefulWidget {
  const FocusModePage({super.key, required this.sessionId});
  final String sessionId;
  @override
  ConsumerState<FocusModePage> createState() => _FocusModePageState();
}

class _FocusModePageState extends ConsumerState<FocusModePage> {
  Timer? _t;
  bool? _wasBreak;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final st = ref.watch(schoolSettingsProvider);
    final list = ref.watch(trackerKindProvider(TrackerKind.schoolStudy)).value ?? const <TrackerRecord>[];
    final s = list.where((x) => x.id == widget.sessionId).firstOrNull;
    final d = ref.watch(schoolDataProvider);
    if (s == null || !s.flag('live')) {
      return Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: Center(
          child: PrismButton(label: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.of(context).pop()),
        ),
      );
    }
    final (label, clock, progress) = studyClock(context, st, s, DateTime.now());
    final isBreak = label != tr(context, 'Studying', 'Estudiando') && !label.startsWith(tr(context, 'Focus', 'Enfoque')) && s.str('mode') == 'pomodoro';
    if (_wasBreak != null && _wasBreak != isBreak) HapticFeedback.mediumImpact();
    _wasBreak = isBreak;
    final cls = d.classById(s.parentId);
    final color = cls == null ? theme.colorScheme.primary : recordColor(cls);
    final note = st.prefsFor(s.memberId)?.studyNotes;
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                children: [
                  Text(cls?.title ?? tr(context, 'Study session', 'Sesión de estudio'), style: theme.textTheme.titleMedium),
                  const Spacer(),
                  IconButton(
                    tooltip: tr(context, 'Leave focus mode (timer keeps running)', 'Salir (el temporizador sigue)'),
                    icon: Icon(AppIcons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: 260,
                height: 260,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _RingPainter(
                        progress: s.str('mode') == 'open' ? null : progress.clamp(0, 1).toDouble(),
                        color: isBreak ? theme.colorScheme.tertiary : color,
                        track: color.withValues(alpha: 0.15),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(clock, style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w300, fontFeatures: const [FontFeature.tabularFigures()])),
                          Text(label, style: theme.textTheme.titleSmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (note != null && note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(note, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                ),
              const Spacer(),
              PrismButton(
                label: tr(context, 'Finish session', 'Terminar sesión'),
                icon: PhosphorIcons.stop(),
                tone: PrismButtonTone.filled,
                onPressed: () async {
                  Navigator.of(context).pop();
                  await finishStudySession(context, ref, s);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small card for a running session.
class LiveStudyCard extends ConsumerStatefulWidget {
  const LiveStudyCard({super.key, required this.session});
  final TrackerRecord session;
  @override
  ConsumerState<LiveStudyCard> createState() => _LiveStudyCardState();
}

class _LiveStudyCardState extends ConsumerState<LiveStudyCard> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final st = ref.watch(schoolSettingsProvider);
    final cls = ref.watch(schoolDataProvider).classById(widget.session.parentId);
    final (label, clock, _) = studyClock(context, st, widget.session, DateTime.now());
    final color = cls == null ? theme.colorScheme.primary : recordColor(cls);
    return SchoolPanel(
      accent: color,
      onTap: () => openFocusMode(context, widget.session.id),
      child: Row(
        children: [
          Icon(AppIcons.timer, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cls?.title ?? tr(context, 'Study session', 'Sesión de estudio'), style: theme.textTheme.titleSmall),
                Text('$label · $clock', style: theme.textTheme.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
          ),
          PrismButton(
            label: tr(context, 'Finish', 'Terminar'),
            density: PrismControlDensity.compact,
            onPressed: () => finishStudySession(context, ref, widget.session),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Flashcards ─────────────────────────────

Future<void> showDeckEditor(BuildContext context, WidgetRef ref, {TrackerRecord? editing}) async {
  final d = ref.read(schoolDataProvider);
  final name = await askText(context, title: editing == null ? tr(context, 'New deck', 'Nuevo mazo') : tr(context, 'Rename deck', 'Renombrar mazo'), initial: editing?.title ?? '');
  if (name == null || name.isEmpty || !context.mounted) return;
  String? cls = editing?.parentId;
  if (editing == null && d.classes.isNotEmpty) {
    final r = await pickMany(
      context,
      title: tr(context, 'Which class? (optional)', '¿Qué clase? (opcional)'),
      options: [for (final c in d.classes) (c.id, c.title)],
      selected: const [],
      single: true,
    );
    cls = r?.firstOrNull;
  }
  final n = ref.read(trackerNotifierProvider.notifier);
  if (editing == null) {
    await n.create(
      kind: TrackerKind.schoolDeck,
      title: name,
      parentId: cls,
      memberId: currentFronterId(ref),
      fields: {if (cls == null) ...ref.read(schoolActionsProvider).profileField()},
    );
  } else {
    await n.save(editing.copyWith(title: name));
  }
}

Future<void> showCardEditor(BuildContext context, WidgetRef ref, String deckId, {TrackerRecord? editing}) async {
  final front = TextEditingController(text: editing?.title ?? '');
  final back = TextEditingController(text: editing?.body ?? '');
  var saved = false, again = false;
  await PrismSheet.show(
    context: context,
    title: editing == null ? tr(context, 'New card', 'Nueva tarjeta') : tr(context, 'Edit card', 'Editar tarjeta'),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: ListenableBuilder(
        listenable: Listenable.merge([front, back]),
        builder: (ctx, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: front, labelText: tr(ctx, 'Front (question / term)', 'Anverso (pregunta / término)'), maxLines: 3, autofocus: true),
            const SizedBox(height: 8),
            PrismTextField(controller: back, labelText: tr(ctx, 'Back (answer)', 'Reverso (respuesta)'), maxLines: 4),
            const SizedBox(height: 12),
            Row(
              children: [
                if (editing != null)
                  PrismButton(
                    label: tr(ctx, 'Delete', 'Eliminar'),
                    tone: PrismButtonTone.destructive,
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      await ref.read(trackerNotifierProvider.notifier).delete(editing.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                const Spacer(),
                if (editing == null)
                  PrismButton(
                    label: tr(ctx, 'Save & add another', 'Guardar y otra'),
                    density: PrismControlDensity.compact,
                    enabled: front.text.trim().isNotEmpty && back.text.trim().isNotEmpty,
                    onPressed: () {
                      saved = true;
                      again = true;
                      Navigator.of(ctx).pop();
                    },
                  ),
                const SizedBox(width: 8),
                PrismButton(
                  label: tr(ctx, 'Save', 'Guardar'),
                  tone: PrismButtonTone.filled,
                  enabled: front.text.trim().isNotEmpty && back.text.trim().isNotEmpty,
                  onPressed: () {
                    saved = true;
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  final f = front.text.trim(), b = back.text.trim();
  front.dispose();
  back.dispose();
  if (!saved) return;
  final n = ref.read(trackerNotifierProvider.notifier);
  if (editing == null) {
    await n.create(kind: TrackerKind.schoolCard, title: f, body: b, parentId: deckId);
  } else {
    await n.save(editing.copyWith(title: f, body: b));
  }
  if (again && context.mounted) await showCardEditor(context, ref, deckId);
}

class DeckPage extends ConsumerWidget {
  const DeckPage({super.key, required this.deckId});
  final String deckId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final deck = d.decks.where((x) => x.id == deckId).firstOrNull;
    if (deck == null) {
      return PrismPageScaffold(
        topBar: PrismTopBar(title: tr(context, 'Deck', 'Mazo'), showBackButton: true),
        body: Center(child: Text(tr(context, 'This deck was deleted.', 'Este mazo se eliminó.'))),
      );
    }
    final cards = d.cards.where((c) => c.parentId == deckId).toList();
    final now = DateTime.now();
    final due = cards.where((c) => cardDue(c, now)).toList();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: deck.title,
        showBackButton: true,
        actions: [
          PrismTopBarAction(icon: AppIcons.add, tooltip: tr(context, 'Add card', 'Añadir tarjeta'), onPressed: () => showCardEditor(context, ref, deckId)),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
          children: [
            SchoolPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, '${cards.length} cards · ${due.length} due for review', '${cards.length} tarjetas · ${due.length} para repasar'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      PrismButton(
                        label: tr(context, 'Review due', 'Repasar'),
                        icon: PhosphorIcons.cards(),
                        tone: PrismButtonTone.filled,
                        enabled: due.isNotEmpty,
                        onPressed: () => _push(context, ReviewPage(cards: due, deck: deck)),
                      ),
                      PrismButton(
                        label: tr(context, 'Review all', 'Repasar todo'),
                        enabled: cards.isNotEmpty,
                        onPressed: () => _push(context, ReviewPage(cards: cards, deck: deck)),
                      ),
                      PrismButton(
                        label: tr(context, 'Practice quiz', 'Cuestionario'),
                        icon: PhosphorIcons.question(),
                        enabled: cards.length >= 4,
                        onPressed: () => _push(context, QuizPage(cards: cards, deck: deck)),
                      ),
                    ],
                  ),
                  if (cards.length < 4)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr(context, 'Quizzes need at least 4 cards.', 'Los cuestionarios necesitan al menos 4 tarjetas.'), style: theme.textTheme.bodySmall),
                    ),
                ],
              ),
            ),
            if (cards.isEmpty) SchoolEmpty(tr(context, 'Add your first card.', 'Añade tu primera tarjeta.'), action: tr(context, 'Add card', 'Añadir tarjeta'), onAction: () => showCardEditor(context, ref, deckId)),
            for (final c in cards)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: PrismSurface(
                  padding: const EdgeInsets.all(12),
                  onTap: () => showCardEditor(context, ref, deckId, editing: c),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title, style: theme.textTheme.titleSmall),
                            Text(c.body ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Text(
                        cardDue(c, now)
                            ? tr(context, 'Due', 'Toca')
                            : tr(context, 'in ${DateTime.parse(c.str('due')!).difference(dayOnly(now)).inDays} d', 'en ${DateTime.parse(c.str('due')!).difference(dayOnly(now)).inDays} d'),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                PrismButton(label: tr(context, 'Rename', 'Renombrar'), density: PrismControlDensity.compact, onPressed: () => showDeckEditor(context, ref, editing: deck)),
                PrismButton(
                  label: tr(context, 'Delete deck', 'Eliminar mazo'),
                  tone: PrismButtonTone.destructive,
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final ok = await confirmSchool(context, tr(context, 'Delete “${deck.title}” and its cards?', '¿Eliminar “${deck.title}” y sus tarjetas?'));
                    if (!ok) return;
                    await ref.read(trackerNotifierProvider.notifier).delete(deck.id, children: true);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Spaced-repetition review: flip, then rate how well you knew it.
class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage({super.key, required this.cards, required this.deck});
  final List<TrackerRecord> cards;
  final TrackerRecord deck;
  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  late final List<TrackerRecord> _queue = [...widget.cards]..shuffle();
  int _i = 0;
  bool _flipped = false;
  int _known = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = _i >= _queue.length;
    return PrismPageScaffold(
      topBar: PrismTopBar(title: widget.deck.title, showBackButton: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: done
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('🎉', style: theme.textTheme.displaySmall),
                    Text(tr(context, 'Reviewed ${_queue.length} · knew $_known', 'Repasadas ${_queue.length} · sabías $_known'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                    PrismButton(label: tr(context, 'Done', 'Listo'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context).pop()),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${_i + 1} / ${_queue.length}', textAlign: TextAlign.center, style: theme.textTheme.labelMedium),
                  const SizedBox(height: 12),
                  Expanded(
                    child: PrismSurface(
                      onTap: () => setState(() => _flipped = !_flipped),
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_queue[_i].title, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                              if (_flipped) ...[
                                const Divider(height: 32),
                                Text(_queue[_i].body ?? '', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                              ] else
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Text(tr(context, 'Tap to show the answer', 'Toca para ver la respuesta'), style: theme.textTheme.bodySmall),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_flipped)
                    Row(
                      children: [
                        for (final (q, en, es) in const [(1, 'Forgot', 'Olvidé'), (3, 'Hard', 'Difícil'), (4, 'Good', 'Bien'), (5, 'Easy', 'Fácil')])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: PrismButton(
                                label: tr(context, en, es),
                                tone: q >= 4 ? PrismButtonTone.filled : PrismButtonTone.subtle,
                                onPressed: () async {
                                  await ref.read(schoolActionsProvider).reviewFlashcard(_queue[_i], q);
                                  setState(() {
                                    if (q >= 3) _known++;
                                    _i++;
                                    _flipped = false;
                                  });
                                },
                              ),
                            ),
                          ),
                      ],
                    )
                  else
                    PrismButton(label: tr(context, 'Show answer', 'Ver respuesta'), tone: PrismButtonTone.filled, onPressed: () => setState(() => _flipped = true)),
                ],
              ),
      ),
    );
  }
}

/// Multiple-choice quiz built from a deck.
class QuizPage extends StatefulWidget {
  const QuizPage({super.key, required this.cards, required this.deck});
  final List<TrackerRecord> cards;
  final TrackerRecord deck;
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  final _rng = math.Random();
  late final List<TrackerRecord> _qs = ([...widget.cards]..shuffle(_rng)).take(10).toList();
  int _i = 0, _score = 0;
  String? _picked;
  late List<String> _options = _build();

  List<String> _build() {
    if (_i >= _qs.length) return const [];
    final right = _qs[_i].body ?? '';
    final others = {
      for (final c in widget.cards)
        if (c.id != _qs[_i].id && (c.body ?? '') != right) c.body ?? '',
    }.toList()
      ..shuffle(_rng);
    return [right, ...others.take(3)]..shuffle(_rng);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = _i >= _qs.length;
    return PrismPageScaffold(
      topBar: PrismTopBar(title: tr(context, 'Quiz · ${widget.deck.title}', 'Cuestionario · ${widget.deck.title}'), showBackButton: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: done
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$_score / ${_qs.length}', style: theme.textTheme.displaySmall),
                    const SizedBox(height: 16),
                    PrismButton(label: tr(context, 'Done', 'Listo'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(context).pop()),
                  ],
                ),
              )
            : ListView(
                children: [
                  Text('${_i + 1} / ${_qs.length}', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Text(_qs[_i].title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  for (final o in _options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PrismSurface(
                        accentColor: _picked == null
                            ? null
                            : o == _qs[_i].body
                            ? Colors.green
                            : o == _picked
                            ? theme.colorScheme.error
                            : null,
                        onTap: _picked != null
                            ? null
                            : () => setState(() {
                                _picked = o;
                                if (o == _qs[_i].body) _score++;
                              }),
                        child: Text(o),
                      ),
                    ),
                  if (_picked != null)
                    PrismButton(
                      label: _i + 1 == _qs.length ? tr(context, 'See score', 'Ver resultado') : tr(context, 'Next', 'Siguiente'),
                      tone: PrismButtonTone.filled,
                      onPressed: () => setState(() {
                        _i++;
                        _picked = null;
                        _options = _build();
                      }),
                    ),
                ],
              ),
      ),
    );
  }
}

// ───────────────────────────── Study tab ─────────────────────────────

class StudyTab extends ConsumerWidget {
  const StudyTab({super.key});

  Future<void> _editPrefs(BuildContext context, WidgetRef ref) async {
    final me = currentFronterId(ref);
    if (me == null) {
      PrismToast.show(context, message: tr(context, 'Set who is fronting to save personal study preferences.', 'Indica quién está al frente para guardar preferencias.'));
      return;
    }
    final s = ref.read(schoolSettingsProvider);
    final p = s.prefsFor(me) ?? const HeadmateSchoolPrefs();
    var focus = p.focusMinutes ?? s.pomodoroWork;
    var brk = p.breakMinutes ?? s.pomodoroBreak;
    final notes = TextEditingController(text: p.studyNotes ?? '');
    var saved = false;
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Study preferences · ${memberNameFor(ref, me) ?? ''}', 'Preferencias · ${memberNameFor(ref, me) ?? ''}'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrackerLabel(tr(ctx, 'Focus length', 'Duración de enfoque')),
              Wrap(spacing: 6, children: [for (final x in const [10, 15, 20, 25, 30, 45, 50]) PrismChip(label: '$x min', selected: focus == x, onTap: () => set(() => focus = x))]),
              TrackerLabel(tr(ctx, 'Break length', 'Duración del descanso')),
              Wrap(spacing: 6, children: [for (final x in const [3, 5, 10, 15]) PrismChip(label: '$x min', selected: brk == x, onTap: () => set(() => brk = x))]),
              const SizedBox(height: 12),
              PrismTextField(controller: notes, labelText: tr(ctx, 'What helps me study (shown in focus mode)', 'Lo que me ayuda a estudiar (en modo enfoque)'), maxLines: 3),
              const SizedBox(height: 12),
              PrismButton(
                label: tr(ctx, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                onPressed: () {
                  saved = true;
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
    final text = notes.text.trim();
    notes.dispose();
    if (!saved) return;
    await ref.read(schoolActionsProvider).setHeadmatePrefs(
      me,
      HeadmateSchoolPrefs(density: p.density, hiddenSections: p.hiddenSections, focusMinutes: focus, breakMinutes: brk, studyNotes: text.isEmpty ? null : text),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final d = ref.watch(schoolDataProvider);
    final now = DateTime.now();
    final live = d.study.where((s) => s.flag('live') && s.endedAt == null).toList();
    final history = d.study.where((s) => !(s.flag('live') && s.endedAt == null)).toList()
      ..sort((a, b) => (b.occurredAt ?? b.createdAt).compareTo(a.occurredAt ?? a.createdAt));
    final weekStart = dayOnly(now).subtract(Duration(days: now.weekday - 1));
    final weekMin = history.where((s) => !(s.occurredAt ?? s.createdAt).isBefore(weekStart)).fold(0, (t, s) => t + (s.integer(SchoolField.minutes) ?? 0));
    final dueCards = d.cards.where((c) => cardDue(c, now)).length;
    final me = currentFronterId(ref);
    final prefs = ref.watch(schoolSettingsProvider).prefsFor(me);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        for (final s in live) LiveStudyCard(session: s),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SchoolHeader(tr(context, 'Study timer', 'Temporizador'), icon: AppIcons.timer),
              Text(
                [
                  tr(context, '${(weekMin / 60).toStringAsFixed(1)} h this week', '${(weekMin / 60).toStringAsFixed(1)} h esta semana'),
                  if (prefs?.focusMinutes != null) tr(context, 'your focus: ${prefs!.focusMinutes} min', 'tu enfoque: ${prefs.focusMinutes} min'),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(label: tr(context, 'Pomodoro', 'Pomodoro'), icon: PhosphorIcons.timer(), tone: PrismButtonTone.filled, onPressed: () => startStudySession(context, ref, mode: StudyMode.pomodoro)),
                  PrismButton(label: tr(context, 'Custom timer', 'Temporizador propio'), onPressed: () => startStudySession(context, ref, mode: StudyMode.timer)),
                  PrismButton(label: tr(context, 'Log past session', 'Registrar sesión pasada'), onPressed: () => showStudyEditor(context)),
                  PrismButton(label: tr(context, 'My preferences', 'Mis preferencias'), icon: PhosphorIcons.userGear(), onPressed: () => _editPrefs(context, ref)),
                ],
              ),
            ],
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(
                tr(context, 'Flashcards', 'Tarjetas'),
                icon: PhosphorIcons.cards(),
                trailing: dueCards > 0 ? SchoolPill(tr(context, '$dueCards due', '$dueCards para hoy')) : null,
                action: tr(context, 'New deck', 'Nuevo mazo'),
                onAction: () => showDeckEditor(context, ref),
              ),
              if (d.decks.isEmpty) Text(tr(context, 'Make a deck to start spaced-repetition review.', 'Crea un mazo para repasar con repetición espaciada.'), style: theme.textTheme.bodySmall),
              for (final k in d.decks)
                PrismListRow(
                  dense: true,
                  padding: EdgeInsets.zero,
                  leading: const Text('🗂️', style: TextStyle(fontSize: 20)),
                  title: Text(k.title),
                  subtitle: Text([
                    tr(context, '${d.cards.where((c) => c.parentId == k.id).length} cards', '${d.cards.where((c) => c.parentId == k.id).length} tarjetas'),
                    ?d.classById(k.parentId)?.title,
                  ].join(' · ')),
                  trailing: Text(tr(context, '${d.cards.where((c) => c.parentId == k.id && cardDue(c, now)).length} due', '${d.cards.where((c) => c.parentId == k.id && cardDue(c, now)).length} hoy')),
                  onTap: () => _push(context, DeckPage(deckId: k.id)),
                ),
            ],
          ),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Notebooks', 'Cuadernos'), icon: PhosphorIcons.notebook()),
              Text(tr(context, 'Shared between headmates — each note shows who wrote in it. Class notes live on each class page.', 'Compartidos entre headmates — cada nota muestra quién escribió. Las notas de clase están en cada clase.'), style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              const SchoolNotesList(limit: 6),
            ],
          ),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'checklist', title: tr(context, 'Exam prep checklists', 'Listas para exámenes'), style: ActListStyle.checklist, withDate: true),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'playlist', title: tr(context, 'Study playlists', 'Listas de música'), withUrl: true),
        ),
        SchoolPanel(
          child: SchoolItemList(type: 'file', title: tr(context, 'Document library', 'Biblioteca de documentos'), style: ActListStyle.media, withUrl: true),
        ),
        SchoolPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SchoolHeader(tr(context, 'Session history', 'Historial'), icon: PhosphorIcons.clockCounterClockwise()),
              if (history.isEmpty) Text(tr(context, 'No sessions yet.', 'Aún no hay sesiones.'), style: theme.textTheme.bodySmall),
              for (final s in history.take(20))
                PrismListRow(
                  dense: true,
                  padding: EdgeInsets.zero,
                  title: Text(d.classById(s.parentId)?.title ?? tr(context, 'General', 'General')),
                  subtitle: Text([
                    fmtDayTime(context, s.occurredAt ?? s.createdAt),
                    if (s.memberId != null) ?memberNameFor(ref, s.memberId),
                    if (s.integer(SchoolField.focus) != null) tr(context, 'focus ${s.integer(SchoolField.focus)}/5', 'enfoque ${s.integer(SchoolField.focus)}/5'),
                  ].join(' · ')),
                  trailing: Text('${s.integer(SchoolField.minutes) ?? 0} min'),
                  onTap: () => showStudyEditor(context, editing: s),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.track});
  final double? progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 10.0;
    final rect = (Offset.zero & size).deflate(w / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    final v = progress;
    if (v != null && v > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, p..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}
