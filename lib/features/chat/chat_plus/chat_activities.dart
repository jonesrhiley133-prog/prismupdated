import 'dart:math';

import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_editors.dart'
    show cardFallback;
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_tools.dart';
import 'package:prism_plurality/features/games/content/prompt_bank.dart'
    as bank;
import 'package:prism_plurality/features/games/content/trivia_bank.dart'
    as trivia;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _uuid = Uuid();

/// How an activity card behaves.
enum ActivityMode {
  /// Everyone can add an answer.
  respond,

  /// Everyone adds the next line (stories, poems, word chains).
  chain,

  /// Pick one of two.
  vote,

  /// Multiple choice with an answer revealed after you guess.
  trivia,

  /// A shared list with tick boxes.
  list,

  /// A note to someone (compliments, postcards, gifts).
  note,
}

const _musicPrompts = [
  'What song has been stuck in your head lately?',
  'Which album would you take to a desert island?',
  'What song makes you feel calm?',
  'Share a song that reminds you of a good memory.',
  'What music do you put on when you need energy?',
  'Which song would play over the credits of today?',
  'What instrument would you love to play?',
  'Which lyric has stayed with you for years?',
  'What was the first song you loved?',
  'What song do you skip every time, and why?',
  'Which song would be our system\'s theme?',
  'What\'s a song you like that surprises people?',
];

const _writingPrompts = [
  'Write about a door you have never opened.',
  'Describe a place using only sounds.',
  'Write a letter to the weather.',
  'A small object tells its own story. What is it?',
  'Write about the last thing you lost and where it went.',
  'Describe a perfect, ordinary morning.',
  'Write a scene where nobody says what they mean.',
  'Someone finds a map in a library book. Where does it lead?',
  'Write about a kindness that nobody saw.',
  'Describe a colour to someone who has never seen it.',
  'Write a conversation between the moon and a streetlight.',
  'What does home smell like?',
];

const _giftEmojis = [
  '🌻',
  '🍵',
  '🧁',
  '🎈',
  '🧸',
  '🌈',
  '⭐',
  '🍪',
  '🪴',
  '🎁',
  '💐',
  '🕯️',
];
const _postcardScenes = ['🏔️', '🏖️', '🌌', '🌲', '🏙️', '🌅', '🌸', '❄️'];

String _pick(Random r, List<String> l) => l[r.nextInt(l.length)];

enum ActivityKind {
  qotd(
    ActivityMode.respond,
    Icons.wb_sunny_outlined,
    'Question of the day',
    'Pregunta del día',
  ),
  starter(
    ActivityMode.respond,
    Icons.chat_outlined,
    'Conversation starter',
    'Tema para empezar',
  ),
  wyr(
    ActivityMode.vote,
    Icons.call_split,
    'Would you rather',
    '¿Qué prefieres?',
  ),
  trivia(ActivityMode.trivia, Icons.quiz_outlined, 'Trivia', 'Trivia'),
  friendship(
    ActivityMode.respond,
    Icons.favorite_border,
    'Get-to-know-you question',
    'Pregunta para conocernos',
  ),
  words(
    ActivityMode.chain,
    Icons.link,
    'Word association',
    'Asociación de palabras',
  ),
  story(
    ActivityMode.chain,
    Icons.menu_book_outlined,
    'Story together',
    'Historia en común',
  ),
  poem(
    ActivityMode.chain,
    Icons.format_quote_outlined,
    'Poem together',
    'Poema en común',
  ),
  writing(
    ActivityMode.respond,
    Icons.edit_note,
    'Writing prompt',
    'Idea para escribir',
  ),
  character(
    ActivityMode.respond,
    Icons.face_retouching_natural,
    'Create a character',
    'Crear un personaje',
  ),
  music(
    ActivityMode.respond,
    Icons.music_note_outlined,
    'Music question',
    'Pregunta musical',
  ),
  bucket(
    ActivityMode.list,
    Icons.checklist_rtl,
    'Shared bucket list',
    'Lista de deseos compartida',
  ),
  compliment(
    ActivityMode.note,
    Icons.auto_awesome_outlined,
    'Compliment card',
    'Tarjeta de cumplido',
  ),
  appreciation(
    ActivityMode.note,
    Icons.volunteer_activism_outlined,
    'Appreciation note',
    'Nota de agradecimiento',
  ),
  postcard(
    ActivityMode.note,
    Icons.landscape_outlined,
    'Digital postcard',
    'Postal digital',
  ),
  birthday(
    ActivityMode.note,
    Icons.cake_outlined,
    'Birthday greeting',
    'Felicitación de cumpleaños',
  ),
  seasonal(
    ActivityMode.note,
    Icons.celebration_outlined,
    'Seasonal greeting',
    'Felicitación de temporada',
  ),
  gift(
    ActivityMode.note,
    Icons.redeem_outlined,
    'Virtual gift',
    'Regalo virtual',
  );

  const ActivityKind(this.mode, this.icon, this.en, this.es);
  final ActivityMode mode;
  final IconData icon;
  final String en;
  final String es;

  static ActivityKind? parse(Object? s) =>
      values.where((v) => v.name == s).firstOrNull;
}

/// A fresh card for [k], drawn from Prism's built-in prompt banks.
Json newActivity(ActivityKind k, {Random? random}) {
  final r = random ?? Random();
  final base = <String, dynamic>{'kind': k.name, 'title': k.en};
  switch (k) {
    case ActivityKind.qotd:
      return {...base, 'prompt': _pick(r, bank.questionCards), 'entries': []};
    case ActivityKind.starter:
      return {
        ...base,
        'prompt': _pick(r, bank.conversationStarters),
        'entries': [],
      };
    case ActivityKind.friendship:
      return {
        ...base,
        'prompt': _pick(r, [...bank.questionCards, ...bank.cozyTruths]),
        'entries': [],
      };
    case ActivityKind.wyr:
      final p = bank.wouldYouRather[r.nextInt(bank.wouldYouRather.length)];
      return {
        ...base,
        'prompt': 'Would you rather…',
        'options': [p.$1, p.$2],
        'votes': <String, dynamic>{},
      };
    case ActivityKind.trivia:
      final all = trivia.allTrivia();
      final q = all[r.nextInt(all.length)];
      final opts = [...q.options]..shuffle(r);
      return {
        ...base,
        'prompt': q.q,
        'options': opts,
        'answer': q.answer,
        'explain': q.explain,
        'votes': <String, dynamic>{},
      };
    case ActivityKind.words:
      return {
        ...base,
        'prompt':
            'Reply with the first word that comes to mind, then pass it on.',
        'entries': [
          {'id': _uuid.v4(), 'text': _pick(r, bank.poetryWords)},
        ],
      };
    case ActivityKind.story:
      return {
        ...base,
        'prompt': 'Add one or two sentences each.',
        'entries': [
          {'id': _uuid.v4(), 'text': _pick(r, bank.storyStarts)},
        ],
      };
    case ActivityKind.poem:
      final words = {for (var i = 0; i < 3; i++) _pick(r, bank.poetryWords)};
      return {
        ...base,
        'prompt': 'One line each. Try to use: ${words.join(', ')}.',
        'entries': [],
      };
    case ActivityKind.writing:
      return {...base, 'prompt': _pick(r, _writingPrompts), 'entries': []};
    case ActivityKind.character:
      final parts = [
        for (final e in bank.characterParts.entries.take(4))
          '${e.key}: ${_pick(r, e.value)}',
      ];
      return {
        ...base,
        'prompt': 'Start from this and add details:\n${parts.join('\n')}',
        'entries': [],
      };
    case ActivityKind.music:
      return {...base, 'prompt': _pick(r, _musicPrompts), 'entries': []};
    case ActivityKind.bucket:
      return {
        ...base,
        'title': 'Bucket list',
        'prompt': 'Things we\'d love to do someday.',
        'items': [],
      };
    case ActivityKind.compliment:
      return {...base, 'emoji': '✨', 'body': _pick(r, bank.affirmations)};
    case ActivityKind.appreciation:
      return {...base, 'emoji': '💛', 'body': ''};
    case ActivityKind.postcard:
      return {...base, 'emoji': _pick(r, _postcardScenes), 'body': ''};
    case ActivityKind.birthday:
      return {...base, 'emoji': '🎂', 'body': 'Happy birthday!'};
    case ActivityKind.seasonal:
      return {...base, 'emoji': '🍂', 'body': ''};
    case ActivityKind.gift:
      return {...base, 'emoji': _pick(r, _giftEmojis), 'body': ''};
  }
}

List<Json> _maps(Object? o) => [
  if (o is List)
    for (final e in o)
      if (e is Map) e.map((k, v) => MapEntry('$k', v)),
];

/// Adds an entry (answer or next line). Pure, for tests.
Json addActivityEntry(Json d, String who, String text) => {
  ...d,
  'entries': [
    ..._maps(d['entries']),
    {
      'id': _uuid.v4(),
      'by': who,
      'text': text.trim(),
      'at': DateTime.now().toIso8601String(),
    },
  ],
};

/// Records [who]'s choice. Pure, for tests.
Json voteActivity(Json d, String who, int option) => {
  ...d,
  'votes': {
    ...((d['votes'] as Map?)?.map((k, v) => MapEntry('$k', v)) ?? const {}),
    who: option,
  },
};

// ── Composer ─────────────────────────────────────────────────────────────────

Future<void> composeActivity(ToolContext c, ActivityKind k) async {
  final data = await PrismSheet.showFullScreen<Json>(
    context: c.context,
    builder: (ctx, scroll) => _ActivityComposer(kind: k, scroll: scroll),
  );
  final author = c.authorId;
  if (data == null || author == null || !c.context.mounted) return;
  final es = Localizations.localeOf(c.context).languageCode == 'es';
  try {
    await c.ref
        .read(chatCardActionsProvider)
        .send(
          conversationId: c.conversationId,
          authorId: author,
          type: CardType.activity,
          data: data,
          fallback: cardFallback(CardType.activity, data, es: es),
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

class _ActivityComposer extends ConsumerStatefulWidget {
  const _ActivityComposer({required this.kind, required this.scroll});
  final ActivityKind kind;
  final ScrollController scroll;
  @override
  ConsumerState<_ActivityComposer> createState() => _ActivityComposerState();
}

class _ActivityComposerState extends ConsumerState<_ActivityComposer> {
  late Json _d = newActivity(widget.kind);
  late final _prompt = TextEditingController(text: '${_d['prompt'] ?? ''}');
  late final _body = TextEditingController(text: '${_d['body'] ?? ''}');
  late final _title = TextEditingController(text: '${_d['title'] ?? ''}');
  String? _to;

  bool get _note => widget.kind.mode == ActivityMode.note;
  bool get _fixed =>
      widget.kind.mode == ActivityMode.trivia ||
      widget.kind.mode == ActivityMode.vote;

  void _shuffle() => setState(() {
    _d = newActivity(widget.kind);
    _prompt.text = '${_d['prompt'] ?? ''}';
    if (_note && widget.kind == ActivityKind.compliment) {
      _body.text = '${_d['body'] ?? ''}';
    }
  });

  @override
  void dispose() {
    _prompt.dispose();
    _body.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[])
        .where((m) => m.isActive)
        .toList();
    final theme = Theme.of(context);
    final ok = _note
        ? _body.text.trim().isNotEmpty
        : (_fixed || _prompt.text.trim().isNotEmpty);
    return TrackerEditorScaffold(
      title: tr(context, k.en, k.es),
      canSave: ok,
      scrollController: widget.scroll,
      onSave: () => Navigator.of(context).pop(<String, dynamic>{
        ..._d,
        'title': _title.text.trim().isEmpty ? k.en : _title.text.trim(),
        if (!_fixed && !_note) 'prompt': _prompt.text.trim(),
        if (_note) 'body': _body.text.trim(),
        if (_note) 'to': ?_to,
      }),
      children: [
        if (k == ActivityKind.bucket || _note)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PrismTextField(
              controller: _title,
              hintText: tr(context, 'Title', 'Título'),
            ),
          ),
        if (_note) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PrismSelect<String?>(
              value: _to,
              labelText: tr(context, 'To', 'Para'),
              items: [
                PrismSelectItem(
                  value: null,
                  label: tr(context, 'Everyone here', 'Todos aquí'),
                ),
                for (final m in members)
                  PrismSelectItem(value: m.id, label: m.name),
              ],
              onChanged: (v) => setState(() => _to = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in {
                  '${_d['emoji']}',
                  ...(k == ActivityKind.postcard
                      ? _postcardScenes
                      : _giftEmojis),
                })
                  PrismChip(
                    label: e,
                    selected: _d['emoji'] == e,
                    onTap: () => setState(() => _d = {..._d, 'emoji': e}),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: PrismTextField(
              controller: _body,
              hintText: tr(context, 'Your message', 'Tu mensaje'),
              minLines: 3,
              maxLines: 8,
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (k == ActivityKind.gift)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                tr(
                  context,
                  'Gifts are just for fun — nothing is bought or paid for.',
                  'Los regalos son solo por diversión: no se compra ni se paga nada.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _fixed
                ? _FixedPreview(d: _d)
                : PrismTextField(
                    controller: _prompt,
                    hintText: tr(context, 'Prompt', 'Propuesta'),
                    minLines: 2,
                    maxLines: 6,
                    onChanged: (_) => setState(() {}),
                  ),
          ),
          if (k != ActivityKind.bucket)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PrismButton(
                  label: tr(context, 'Another one', 'Otra'),
                  icon: Icons.shuffle,
                  tone: PrismButtonTone.subtle,
                  density: PrismControlDensity.compact,
                  onPressed: _shuffle,
                ),
              ),
            ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _FixedPreview extends StatelessWidget {
  const _FixedPreview({required this.d});
  final Json d;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final opts = [for (final o in (d['options'] as List? ?? const [])) '$o'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${d['prompt']}', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final o in opts)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('•  $o'),
          ),
        if (d['answer'] != null)
          Text(
            tr(
              context,
              'The answer stays hidden until each person guesses.',
              'La respuesta se oculta hasta que cada persona responde.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

// ── Card body ────────────────────────────────────────────────────────────────

class _ActivityBody extends ConsumerStatefulWidget {
  const _ActivityBody(this.c);
  final CardContext c;
  @override
  ConsumerState<_ActivityBody> createState() => _ActivityBodyState();
}

class _ActivityBodyState extends ConsumerState<_ActivityBody> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Map<String, String> get _names => {
    for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
      m.id: m.name,
  };

  Widget _inputRow(String hint, void Function(String) onSend) {
    final c = widget.c;
    if (!c.canInteract) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: PrismTextField(
              controller: _input,
              hintText: hint,
              minLines: 1,
              maxLines: 4,
            ),
          ),
          PrismIconButton(
            icon: Icons.send,
            tooltip: tr(context, 'Add', 'Añadir'),
            onPressed: () {
              final t = _input.text.trim();
              if (t.isEmpty) return;
              _input.clear();
              onSend(t);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final d = c.d;
    final k = ActivityKind.parse(d['kind']);
    if (k == null) return Text('${d['prompt'] ?? ''}', style: c.body);
    final names = _names;
    final me = c.me;
    switch (k.mode) {
      case ActivityMode.respond:
      case ActivityMode.chain:
        final entries = _maps(d['entries']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${d['prompt'] ?? ''}', style: c.body),
            const SizedBox(height: 6),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (e['by'] != null)
                        TextSpan(
                          text: '${names[e['by']] ?? '?'}  ',
                          style: c.muted.copyWith(fontWeight: FontWeight.w700),
                        ),
                      TextSpan(text: '${e['text']}', style: c.body),
                    ],
                  ),
                ),
              ),
            _inputRow(
              k.mode == ActivityMode.chain
                  ? tr(context, 'Add the next line', 'Añade la siguiente línea')
                  : tr(context, 'Your answer', 'Tu respuesta'),
              (t) => c.update(ref, (d) => addActivityEntry(d, me!, t)),
            ),
          ],
        );
      case ActivityMode.vote:
      case ActivityMode.trivia:
        final opts = [
          for (final o in (d['options'] as List? ?? const [])) '$o',
        ];
        final votes =
            (d['votes'] as Map?)?.map((k, v) => MapEntry('$k', v)) ??
            const <String, dynamic>{};
        final mine = me == null ? null : votes[me] as int?;
        final reveal = k.mode == ActivityMode.vote || mine != null;
        final answer = d['answer'] as String?;
        final theme = Theme.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${d['prompt'] ?? ''}',
              style: c.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < opts.length; i++)
              Builder(
                builder: (context) {
                  final who = [
                    for (final e in votes.entries)
                      if (e.value == i) names[e.key] ?? '?',
                  ];
                  final right = answer != null && opts[i] == answer;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap:
                          c.canInteract &&
                              (k.mode == ActivityMode.vote || mine == null)
                          ? () => c.update(ref, (d) => voteActivity(d, me!, i))
                          : null,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: mine == i
                                ? theme.colorScheme.primary
                                : c.textColor.withValues(alpha: 0.25),
                            width: mine == i ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (reveal && answer != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  right
                                      ? Icons.check_circle
                                      : Icons.circle_outlined,
                                  size: 16,
                                  color: right
                                      ? theme.colorScheme.primary
                                      : c.textColor.withValues(alpha: 0.4),
                                ),
                              ),
                            Expanded(child: Text(opts[i], style: c.body)),
                            if (reveal && who.isNotEmpty)
                              Text(who.join(', '), style: c.muted),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (k.mode == ActivityMode.trivia &&
                mine != null &&
                '${d['explain'] ?? ''}'.isNotEmpty)
              Text('${d['explain']}', style: c.muted),
            if (k.mode == ActivityMode.trivia && mine == null)
              Text(
                tr(
                  context,
                  'Guess to see the answer.',
                  'Responde para ver la solución.',
                ),
                style: c.muted,
              ),
          ],
        );
      case ActivityMode.list:
        final items = _maps(d['items']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${d['prompt'] ?? ''}', style: c.muted),
            for (final it in items)
              InkWell(
                onTap: c.canInteract
                    ? () => c.update(
                        ref,
                        (d) => {
                          ...d,
                          'items': [
                            for (final x in _maps(d['items']))
                              x['id'] == it['id']
                                  ? {
                                      ...x,
                                      'done': x['done'] != true,
                                      'doneBy': me,
                                    }
                                  : x,
                          ],
                        },
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        it['done'] == true
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 18,
                        color: c.textColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${it['text']}',
                          style: c.body.copyWith(
                            decoration: it['done'] == true
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      if (it['by'] != null)
                        Text(names[it['by']] ?? '', style: c.muted),
                    ],
                  ),
                ),
              ),
            _inputRow(
              tr(context, 'Add something', 'Añade algo'),
              (t) => c.update(
                ref,
                (d) => {
                  ...d,
                  'items': [
                    ..._maps(d['items']),
                    {'id': _uuid.v4(), 'text': t, 'by': me, 'done': false},
                  ],
                },
              ),
            ),
          ],
        );
      case ActivityMode.note:
        final to = d['to'] as String?;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${d['emoji'] ?? '✨'}', style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (to != null)
                    Text(
                      tr(
                        context,
                        'For ${names[to] ?? '?'}',
                        'Para ${names[to] ?? '?'}',
                      ),
                      style: c.muted,
                    ),
                  Text('${d['body'] ?? ''}', style: c.body),
                ],
              ),
            ),
          ],
        );
    }
  }
}

bool _registered = false;

/// Registers the activity card renderer and one tool per activity.
void registerChatActivities() {
  cardRenderers[CardType.activity] = (context, ref, c) => _ActivityBody(c);
  if (_registered) return;
  _registered = true;
  extraChatTools.addAll([
    for (final k in ActivityKind.values)
      ChatTool(
        id: 'activity.${k.name}',
        category: ToolCategory.activities,
        en: k.en,
        es: k.es,
        icon: k.icon,
        run: (c) => composeActivity(c, k),
      ),
  ]);
}
