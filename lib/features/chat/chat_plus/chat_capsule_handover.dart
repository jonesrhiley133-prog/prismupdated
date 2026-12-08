import 'dart:async';

import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_editors.dart'
    show cardFallback;
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_views.dart'
    show conversationLabel;
import 'package:prism_plurality/features/chat/chat_plus/chat_tools.dart';
import 'package:prism_plurality/features/chat/navigation/open_chat_conversation.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _uuid = Uuid();

String _when(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatMediumDate(t)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
}

Map<String, String> _names(WidgetRef ref) => {
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
    m.id: m.name,
};

List<Json> _maps(Object? o) => [
  if (o is List)
    for (final e in o)
      if (e is Map) e.map((k, v) => MapEntry('$k', v)),
];

Json _logged(Json d, String who, String action, [Object? detail]) => {
  ...d,
  'history': [
    ..._maps(d['history']),
    {
      'at': DateTime.now().toIso8601String(),
      'by': who,
      'action': action,
      'detail': ?detail,
    },
  ].reversed.take(200).toList().reversed.toList(),
};

Future<void> _sendCard(ToolContext c, CardType type, Json data) async {
  final author = c.authorId;
  if (author == null) return;
  final es = Localizations.localeOf(c.context).languageCode == 'es';
  try {
    await c.ref
        .read(chatCardActionsProvider)
        .send(
          conversationId: c.conversationId,
          authorId: author,
          type: type,
          data: data,
          fallback: cardFallback(type, data, es: es),
          replyToId: c.replyToId,
        );
  } catch (e) {
    if (c.context.mounted) {
      PrismToast.error(
        c.context,
        message: tr(c.context, 'Couldn’t send: $e', 'No se pudo enviar: $e'),
      );
    }
  }
}

Widget _sheetNote(BuildContext context, String s, {IconData? icon}) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon ?? Icons.info_outline,
          size: 16,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            s,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// Time capsules
// ═══════════════════════════════════════════════════════════════════════════

/// Capsule data: title, body, openAt, forMember (optional), opened
/// [{by, at}].
bool capsuleLocked(Json d, DateTime now) {
  final at = DateTime.tryParse('${d['openAt'] ?? ''}');
  return at == null || now.isBefore(at);
}

bool capsuleOpenedBy(Json d, String? who) =>
    who != null && _maps(d['opened']).any((o) => o['by'] == who);

Future<void> composeTimeCapsule(ToolContext c) async {
  final data = await PrismSheet.showFullScreen<Json>(
    context: c.context,
    builder: (ctx, scroll) => _CapsuleComposer(scroll: scroll),
  );
  if (data == null || !c.context.mounted) return;
  await _sendCard(c, CardType.capsule, data);
}

class _CapsuleComposer extends ConsumerStatefulWidget {
  const _CapsuleComposer({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_CapsuleComposer> createState() => _CapsuleComposerState();
}

class _CapsuleComposerState extends ConsumerState<_CapsuleComposer> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 30));
  TimeOfDay _tod = const TimeOfDay(hour: 9, minute: 0);
  String? _for;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  DateTime get _openAt =>
      DateTime(_date.year, _date.month, _date.day, _tod.hour, _tod.minute);

  @override
  Widget build(BuildContext context) {
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[])
        .where((m) => m.isActive)
        .toList();
    final ok = _body.text.trim().isNotEmpty && _openAt.isAfter(DateTime.now());
    final l = MaterialLocalizations.of(context);
    return TrackerEditorScaffold(
      title: tr(context, 'Time capsule', 'Cápsula del tiempo'),
      canSave: ok,
      scrollController: widget.scroll,
      onSave: () => Navigator.of(context).pop(<String, dynamic>{
        'title': _title.text.trim().isEmpty
            ? tr(context, 'A message for later', 'Un mensaje para después')
            : _title.text.trim(),
        'body': _body.text.trim(),
        'openAt': _openAt.toIso8601String(),
        'forMember': ?_for,
      }),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: PrismTextField(
            controller: _title,
            hintText: tr(
              context,
              'Title (shown while locked)',
              'Título (visible mientras está cerrada)',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismTextField(
            controller: _body,
            hintText: tr(
              context,
              'What should it say when it opens?',
              '¿Qué debe decir cuando se abra?',
            ),
            minLines: 5,
            maxLines: 14,
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (b) => PrismListRow(
            leading: const Icon(Icons.event_outlined),
            title: Text(tr(context, 'Opens on', 'Se abre el')),
            trailing: Text(l.formatMediumDate(_date)),
            onTap: () async {
              final d = await showPrismDatePicker(
                context: context,
                anchorContext: b,
                initialDate: _date,
                firstDate: DateTime.now(),
              );
              if (d != null) setState(() => _date = d);
            },
          ),
        ),
        Builder(
          builder: (b) => PrismListRow(
            leading: const Icon(Icons.schedule),
            title: Text(tr(context, 'At', 'A las')),
            trailing: Text(l.formatTimeOfDay(_tod)),
            onTap: () async {
              final t = await showPrismTimePicker(
                context: context,
                anchorContext: b,
                initialTime: _tod,
              );
              if (t != null) setState(() => _tod = t);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: PrismSelect<String?>(
            value: _for,
            labelText: tr(context, 'For', 'Para'),
            items: [
              PrismSelectItem(
                value: null,
                label: tr(context, 'Anyone here', 'Cualquiera aquí'),
              ),
              for (final m in members)
                PrismSelectItem(value: m.id, label: m.name),
            ],
            onChanged: (v) => setState(() => _for = v),
          ),
        ),
        if (!_openAt.isAfter(DateTime.now()))
          _sheetNote(
            context,
            tr(
              context,
              'Pick a time in the future.',
              'Elige un momento futuro.',
            ),
            icon: Icons.error_outline,
          ),
        _sheetNote(
          context,
          tr(
            context,
            'Prism keeps the message hidden in the app until then. It is locked, not encrypted: it is stored on this device like other messages and included in backups.',
            'Prism oculta el mensaje en la app hasta entonces. Está bloqueado, no cifrado: se guarda en este dispositivo como los demás mensajes y se incluye en las copias de seguridad.',
          ),
          icon: Icons.lock_outline,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _CapsuleBody extends ConsumerStatefulWidget {
  const _CapsuleBody(this.c);
  final CardContext c;
  @override
  ConsumerState<_CapsuleBody> createState() => _CapsuleBodyState();
}

class _CapsuleBodyState extends ConsumerState<_CapsuleBody> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final d = c.d;
    final names = _names(ref);
    final openAt = DateTime.tryParse('${d['openAt'] ?? ''}');
    final now = DateTime.now();
    final forWho = d['forMember'] as String?;
    final forLine = forWho == null
        ? null
        : tr(
            context,
            'For ${names[forWho] ?? '?'}',
            'Para ${names[forWho] ?? '?'}',
          );
    if (openAt == null) return Text('—', style: c.body);
    if (capsuleLocked(d, now)) {
      final left = openAt.difference(now);
      final dd = left.inDays, hh = left.inHours % 24, mm = left.inMinutes % 60;
      final countdown = [
        if (dd > 0) tr(context, '$dd d', '$dd d'),
        if (dd > 0 || hh > 0) '$hh h',
        '$mm min',
      ].join(' ');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: c.textColor),
              const SizedBox(width: 6),
              Text(
                tr(context, 'Opens in $countdown', 'Se abre en $countdown'),
                style: c.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(_when(context, openAt), style: c.muted),
          if (forLine != null) Text(forLine, style: c.muted),
        ],
      );
    }
    final mine = capsuleOpenedBy(d, c.me);
    final opened = _maps(d['opened']);
    if (!mine) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, 'Ready to open', 'Lista para abrir'),
            style: c.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (forLine != null) Text(forLine, style: c.muted),
          if (opened.isNotEmpty)
            Text(
              tr(
                context,
                'Opened by ${opened.map((o) => names[o['by']] ?? '?').join(', ')}',
                'Abierta por ${opened.map((o) => names[o['by']] ?? '?').join(', ')}',
              ),
              style: c.muted,
            ),
          const SizedBox(height: 8),
          PrismButton(
            label: tr(context, 'Open', 'Abrir'),
            icon: Icons.lock_open_outlined,
            tone: PrismButtonTone.filled,
            density: PrismControlDensity.compact,
            enabled: c.canInteract,
            onPressed: () => c.update(
              ref,
              (d) => {
                ...d,
                'opened': [
                  ..._maps(d['opened']),
                  {'by': c.me, 'at': DateTime.now().toIso8601String()},
                ],
              },
            ),
          ),
          if (c.me == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(
                  context,
                  'Choose who is speaking to open it.',
                  'Elige quién habla para abrirla.',
                ),
                style: c.muted,
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText('${d['body'] ?? ''}', style: c.body),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Sealed ${_when(context, c.card.record.createdAt)} · opened ${_when(context, openAt)}',
            'Sellada ${_when(context, c.card.record.createdAt)} · abierta ${_when(context, openAt)}',
          ),
          style: c.muted,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Fronting handovers
// ═══════════════════════════════════════════════════════════════════════════

enum HandoverState {
  open(Icons.radio_button_unchecked, 'To do', 'Pendiente'),
  acknowledged(Icons.visibility_outlined, 'Acknowledged', 'Visto'),
  completed(Icons.check_circle_outline, 'Completed', 'Hecho'),
  postponed(Icons.update, 'Postponed', 'Pospuesto'),
  attention(Icons.priority_high, 'Needs attention', 'Necesita atención');

  const HandoverState(this.icon, this.en, this.es);
  final IconData icon;
  final String en;
  final String es;

  static HandoverState parse(Object? s) =>
      values.where((v) => v.name == s).firstOrNull ?? HandoverState.open;
}

class HandoverTemplate {
  const HandoverTemplate(this.id, this.en, this.es, this.itemsEn, this.itemsEs);
  final String id;
  final String en;
  final String es;
  final List<String> itemsEn;
  final List<String> itemsEs;
}

const handoverTemplates = <HandoverTemplate>[
  HandoverTemplate(
    'general',
    'General check-in',
    'Revisión general',
    [
      'How the body is doing (food, water, sleep, pain)',
      'Where we are and what we were doing',
      'Anything that needs doing soon',
      'Anyone we are waiting to hear from',
    ],
    [
      'Cómo está el cuerpo (comida, agua, sueño, dolor)',
      'Dónde estamos y qué hacíamos',
      'Algo que haya que hacer pronto',
      'Alguien de quien esperamos noticias',
    ],
  ),
  HandoverTemplate(
    'morning',
    'Morning',
    'Mañana',
    [
      'Medication taken?',
      'Breakfast',
      'Today’s plans and appointments',
      'What to bring when leaving',
    ],
    [
      '¿Medicación tomada?',
      'Desayuno',
      'Planes y citas de hoy',
      'Qué llevar al salir',
    ],
  ),
  HandoverTemplate(
    'evening',
    'Evening',
    'Noche',
    [
      'Evening medication',
      'Dinner',
      'Anything left unfinished today',
      'Alarm set for tomorrow',
    ],
    [
      'Medicación de la noche',
      'Cena',
      'Algo que quedó a medias hoy',
      'Alarma puesta para mañana',
    ],
  ),
  HandoverTemplate(
    'workday',
    'Work or school day',
    'Día de trabajo o clase',
    [
      'Tasks in progress',
      'Messages to answer',
      'Deadlines coming up',
      'Who we talked to today',
    ],
    [
      'Tareas en curso',
      'Mensajes por responder',
      'Plazos próximos',
      'Con quién hablamos hoy',
    ],
  ),
  HandoverTemplate(
    'appointment',
    'Appointment',
    'Cita',
    [
      'What the appointment was about',
      'What was decided',
      'Follow-ups to book or do',
      'Questions to ask next time',
    ],
    [
      'De qué trataba la cita',
      'Qué se decidió',
      'Seguimientos que reservar o hacer',
      'Preguntas para la próxima vez',
    ],
  ),
  HandoverTemplate(
    'selfcare',
    'Self-care',
    'Autocuidado',
    [
      'Drink some water',
      'Eat something',
      'Take a break from screens',
      'Check in with how you feel',
    ],
    [
      'Bebe agua',
      'Come algo',
      'Descansa de las pantallas',
      'Fíjate en cómo te sientes',
    ],
  ),
  HandoverTemplate(
    'rough',
    'Rough day',
    'Día difícil',
    [
      'What happened (as much as is okay to share)',
      'What helped',
      'What to avoid for now',
      'Who to reach out to if needed',
    ],
    [
      'Qué pasó (lo que se pueda compartir)',
      'Qué ayudó',
      'Qué evitar por ahora',
      'A quién acudir si hace falta',
    ],
  ),
  HandoverTemplate(
    'social',
    'Social plans',
    'Planes sociales',
    [
      'Who we are seeing and when',
      'What they know about us',
      'Conversations to continue',
      'Promises we made',
    ],
    [
      'A quién vemos y cuándo',
      'Qué saben de nosotros',
      'Conversaciones para continuar',
      'Promesas que hicimos',
    ],
  ),
  HandoverTemplate('blank', 'Blank', 'En blanco', [], []),
];

Future<void> composeHandover(ToolContext c) async {
  final data = await PrismSheet.showFullScreen<Json>(
    context: c.context,
    builder: (ctx, scroll) => _HandoverComposer(scroll: scroll),
  );
  if (data == null || !c.context.mounted) return;
  await _sendCard(c, CardType.handover, data);
}

class _HandoverComposer extends StatefulWidget {
  const _HandoverComposer({required this.scroll});
  final ScrollController scroll;
  @override
  State<_HandoverComposer> createState() => _HandoverComposerState();
}

class _HandoverComposerState extends State<_HandoverComposer> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  final List<TextEditingController> _items = [];
  String _template = 'general';
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_filled) {
      _filled = true;
      _apply(handoverTemplates.first);
    }
  }

  void _apply(HandoverTemplate t) {
    final es = tr(context, 'en', 'es') == 'es';
    for (final i in _items) {
      i.dispose();
    }
    _items
      ..clear()
      ..addAll([
        for (final s in es ? t.itemsEs : t.itemsEn)
          TextEditingController(text: s),
      ]);
    if (_items.isEmpty) _items.add(TextEditingController());
    _template = t.id;
    if (_title.text.trim().isEmpty ||
        handoverTemplates.any(
          (x) => _title.text == x.en || _title.text == x.es,
        )) {
      _title.text = t.id == 'blank' ? '' : (es ? t.es : t.en);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final i in _items)
        if (i.text.trim().isNotEmpty) i.text.trim(),
    ];
    return TrackerEditorScaffold(
      title: tr(context, 'Fronting handover', 'Relevo de frente'),
      canSave: items.isNotEmpty || _note.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: () => Navigator.of(context).pop(<String, dynamic>{
        'title': _title.text.trim().isEmpty
            ? tr(context, 'Handover', 'Relevo')
            : _title.text.trim(),
        'note': _note.text.trim(),
        'template': _template,
        'items': [
          for (final s in items) {'id': _uuid.v4(), 'text': s, 'state': 'open'},
        ],
      }),
      children: [
        _sheetNote(
          context,
          tr(
            context,
            'Leave notes for whoever fronts next. Anyone who reads it can mark items as acknowledged, done, postponed or needing attention.',
            'Deja notas para quien esté al frente después. Quien lo lea puede marcar cada punto como visto, hecho, pospuesto o que necesita atención.',
          ),
          icon: Icons.swap_horiz,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in handoverTemplates)
                PrismChip(
                  label: tr(context, t.en, t.es),
                  selected: _template == t.id,
                  onTap: () => setState(() => _apply(t)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: PrismTextField(
            controller: _title,
            hintText: tr(context, 'Title', 'Título'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismTextField(
            controller: _note,
            hintText: tr(
              context,
              'Anything to know first? (optional)',
              '¿Algo que saber primero? (opcional)',
            ),
            minLines: 2,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            tr(context, 'Items', 'Puntos'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (var i = 0; i < _items.length; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _items[i],
                    hintText: tr(context, 'Item', 'Punto'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(() {
                    _items.removeAt(i).dispose();
                    if (_items.isEmpty) _items.add(TextEditingController());
                  }),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: tr(context, 'Add item', 'Añadir punto'),
              icon: Icons.add,
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              onPressed: () =>
                  setState(() => _items.add(TextEditingController())),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Counts of item states, for list subtitles and tests.
Map<HandoverState, int> handoverCounts(Json d) {
  final out = {for (final s in HandoverState.values) s: 0};
  for (final i in _maps(d['items'])) {
    final s = HandoverState.parse(i['state']);
    out[s] = out[s]! + 1;
  }
  return out;
}

/// Sets one item's state, recording who and when.
Json setHandoverItem(
  Json d,
  String itemId,
  HandoverState state,
  String who, {
  String? note,
}) {
  final items = [
    for (final i in _maps(d['items']))
      if (i['id'] == itemId)
        {
          ...i,
          'state': state.name,
          'by': who,
          'at': DateTime.now().toIso8601String(),
          'note': ?note,
        }
      else
        i,
  ];
  final text = _maps(
    d['items'],
  ).where((i) => i['id'] == itemId).map((i) => i['text']).firstOrNull;
  return _logged({...d, 'items': items}, who, state.name, text);
}

class _HandoverBody extends ConsumerWidget {
  const _HandoverBody(this.c);
  final CardContext c;

  Future<void> _pick(BuildContext context, WidgetRef ref, Json item) async {
    final me = c.me;
    if (me == null || !c.canInteract) return;
    HandoverState? picked;
    final note = TextEditingController(text: '${item['note'] ?? ''}');
    await PrismSheet.show<void>(
      context: context,
      title: '${item['text'] ?? ''}',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: PrismTextField(
              controller: note,
              hintText: tr(
                ctx,
                'Add a note (optional)',
                'Añade una nota (opcional)',
              ),
            ),
          ),
          for (final s in HandoverState.values)
            PrismListRow(
              leading: Icon(s.icon),
              title: Text(tr(ctx, s.en, s.es)),
              selected: HandoverState.parse(item['state']) == s,
              onTap: () {
                picked = s;
                Navigator.of(ctx).pop();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    final n = note.text.trim();
    note.dispose();
    final p = picked;
    if (p == null) return;
    c.update(
      ref,
      (d) => setHandoverItem(
        d,
        '${item['id']}',
        p,
        me,
        note: n.isEmpty ? null : n,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = c.d;
    final names = _names(ref);
    final theme = Theme.of(context);
    final items = _maps(d['items']);
    final from = names[c.card.creatorId] ?? '?';
    final note = '${d['note'] ?? ''}'.trim();
    final counts = handoverCounts(d);
    final done = counts[HandoverState.completed]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(
            context,
            'From $from, for whoever fronts next',
            'De $from, para quien esté al frente después',
          ),
          style: c.muted,
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(note, style: c.body),
        ],
        const SizedBox(height: 6),
        for (final i in items)
          Builder(
            builder: (context) {
              final s = HandoverState.parse(i['state']);
              final at = DateTime.tryParse('${i['at'] ?? ''}');
              final color = switch (s) {
                HandoverState.attention => theme.colorScheme.error,
                HandoverState.completed => theme.colorScheme.primary,
                _ => c.textColor,
              };
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: c.canInteract ? () => _pick(context, ref, i) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(s.icon, size: 18, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i['text'] ?? ''}',
                              style: c.body.copyWith(
                                decoration: s == HandoverState.completed
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            if (s != HandoverState.open)
                              Text(
                                [
                                  tr(context, s.en, s.es),
                                  if (i['by'] != null) names[i['by']] ?? '?',
                                  if (at != null) _when(context, at),
                                ].join(' · '),
                                style: c.muted,
                              ),
                            if ('${i['note'] ?? ''}'.isNotEmpty)
                              Text('“${i['note']}”', style: c.muted),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                tr(
                  context,
                  '$done of ${items.length} done',
                  '$done de ${items.length} hechos',
                ),
                style: c.muted,
              ),
            ),
            if (c.canInteract &&
                items.any(
                  (i) => HandoverState.parse(i['state']) == HandoverState.open,
                ))
              PrismButton(
                label: tr(context, 'Acknowledge all', 'Marcar todo visto'),
                tone: PrismButtonTone.subtle,
                density: PrismControlDensity.compact,
                onPressed: () => c.update(ref, (d) {
                  var next = d;
                  for (final i in _maps(d['items'])) {
                    if (HandoverState.parse(i['state']) == HandoverState.open) {
                      next = setHandoverItem(
                        next,
                        '${i['id']}',
                        HandoverState.acknowledged,
                        c.me!,
                      );
                    }
                  }
                  return next;
                }),
              ),
            PrismIconButton(
              icon: Icons.history,
              tooltip: tr(context, 'History', 'Historial'),
              onPressed: () => showHandoverHistory(context, ref, c.card),
            ),
          ],
        ),
      ],
    );
  }
}

/// Who changed what on one handover, newest first.
Future<void> showHandoverHistory(
  BuildContext context,
  WidgetRef ref,
  ChatCard card,
) {
  final names = {
    for (final m in ref.read(allMembersProvider).value ?? const <Member>[])
      m.id: m.name,
  };
  final h = _maps(card.data['history']).reversed.toList();
  return PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Handover history', 'Historial del relevo'),
    builder: (ctx) => h.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                ctx,
                'Nobody has updated this handover yet.',
                'Nadie ha actualizado este relevo todavía.',
              ),
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in h)
                PrismListRow(
                  dense: true,
                  leading: Icon(HandoverState.parse(e['action']).icon),
                  title: Text(
                    '${names[e['by']] ?? '?'} · ${tr(ctx, HandoverState.parse(e['action']).en, HandoverState.parse(e['action']).es)}',
                  ),
                  subtitle: Text(
                    [
                      if (e['detail'] != null) '${e['detail']}',
                      if (DateTime.tryParse('${e['at']}') case final t?)
                        _when(ctx, t),
                    ].join('\n'),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
  );
}

/// Every handover across conversations, newest first.
class HandoverHistoryScreen extends ConsumerWidget {
  const HandoverHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards =
        ref
            .watch(chatCardsProvider)
            .values
            .where((c) => c.type == CardType.handover)
            .toList()
          ..sort((a, b) => b.record.createdAt.compareTo(a.record.createdAt));
    final names = _names(ref);
    final convs = ref.watch(conversationsProvider).value ?? const [];
    final es = tr(context, 'en', 'es') == 'es';
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Handovers', 'Relevos'),
        showBackButton: true,
      ),
      body: cards.isEmpty
          ? EmptyState(
              icon: const Icon(Icons.swap_horiz),
              title: tr(context, 'No handovers yet', 'Aún no hay relevos'),
              subtitle: tr(
                context,
                'Send one from the Tools menu in a conversation to leave notes for whoever fronts next.',
                'Envía uno desde el menú Herramientas de una conversación para dejar notas a quien esté al frente después.',
              ),
            )
          : ListView(
              padding: EdgeInsets.only(bottom: NavBarInset.of(context) + 16),
              children: [
                for (final card in cards)
                  Builder(
                    builder: (context) {
                      final counts = handoverCounts(card.data);
                      final total = counts.values.fold(0, (a, b) => a + b);
                      final conv = convs
                          .where((c) => c.id == card.conversationId)
                          .firstOrNull;
                      return PrismListRow(
                        leading: Icon(
                          counts[HandoverState.attention]! > 0
                              ? Icons.priority_high
                              : Icons.swap_horiz,
                          color: counts[HandoverState.attention]! > 0
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                        title: Text(card.title),
                        subtitle: Text(
                          [
                            '${names[card.creatorId] ?? '?'} · ${_when(context, card.record.createdAt)}',
                            [
                              tr(
                                context,
                                '${counts[HandoverState.completed]} of $total done',
                                '${counts[HandoverState.completed]} de $total hechos',
                              ),
                              if (counts[HandoverState.attention]! > 0)
                                tr(
                                  context,
                                  '${counts[HandoverState.attention]} need attention',
                                  '${counts[HandoverState.attention]} necesitan atención',
                                ),
                              if (counts[HandoverState.postponed]! > 0)
                                tr(
                                  context,
                                  '${counts[HandoverState.postponed]} postponed',
                                  '${counts[HandoverState.postponed]} pospuestos',
                                ),
                            ].join(' · '),
                            if (conv != null)
                              conversationLabel(conv, names, es: es),
                          ].join('\n'),
                        ),
                        showChevron: true,
                        onTap: () => _openDetail(context, ref, card),
                      );
                    },
                  ),
              ],
            ),
    );
  }

  void _openDetail(BuildContext context, WidgetRef ref, ChatCard card) {
    PrismSheet.show<void>(
      context: context,
      title: card.title,
      builder: (ctx) => Consumer(
        builder: (ctx, r, _) {
          final live = r.watch(chatCardProvider(card.id)) ?? card;
          final me = r.watch(speakingAsProvider);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HandoverBody(
                  CardContext(
                    card: live,
                    me: me,
                    canInteract: me != null,
                    textColor: Theme.of(ctx).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                PrismButton(
                  label: tr(ctx, 'Open conversation', 'Abrir conversación'),
                  icon: Icons.forum_outlined,
                  tone: PrismButtonTone.subtle,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    openChatConversation(
                      context,
                      ref,
                      conversationId: live.conversationId,
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Registers the capsule and handover renderers.
void registerCapsuleHandoverRenderers() {
  cardRenderers[CardType.capsule] = (context, ref, c) => _CapsuleBody(c);
  cardRenderers[CardType.handover] = (context, ref, c) => _HandoverBody(c);
}
