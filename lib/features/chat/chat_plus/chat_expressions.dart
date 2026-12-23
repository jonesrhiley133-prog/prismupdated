import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_composer_bridge.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_tools.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart'
    show pickMembers;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

abstract final class ChatExprKind {
  static const expr = 'chatplus.expr';
}

/// Built-in expressions: (text, short description).
const kaomoji = <(String, String)>[
  ('(◕‿◕)', 'happy'),
  ('(｡•̀ᴗ-)✧', 'wink'),
  ('(づ｡◕‿‿◕｡)づ', 'hug'),
  ('(っ˘ω˘ς )', 'cosy'),
  ('ʕ•ᴥ•ʔ', 'bear'),
  ('(=^･ω･^=)', 'cat'),
  ('(｡♥‿♥｡)', 'love'),
  ('(╥﹏╥)', 'crying'),
  ('(´・ω・`)', 'sad'),
  ('(¬‿¬)', 'smirk'),
  ('(ﾉ◕ヮ◕)ﾉ*:･ﾟ✧', 'excited'),
  ('(¯\\_(ツ)_/¯)', 'shrug'),
  ('(⊙_⊙)', 'shocked'),
  ('(－‸ლ)', 'facepalm'),
  ('(•_•)', 'neutral'),
  ('( ˘▽˘)っ♨', 'tea'),
  ('(*^▽^*)', 'cheerful'),
  ('(｡•́︿•̀｡)', 'pout'),
  ('(✿◠‿◠)', 'flower'),
  ('(っ◔◡◔)っ ♥', 'giving love'),
  ('(◡ ‿ ◡ ✿)', 'calm'),
  ('(｀・ω・´)', 'determined'),
  ('(｡>﹏<｡)', 'flustered'),
  ('(⌒‿⌒)', 'content'),
  ('(￣o￣) zzZ', 'sleepy'),
  ('٩(◕‿◕｡)۶', 'celebrate'),
  ('(◠‿◠✿)', 'gentle'),
  ('ᕦ(ò_óˇ)ᕤ', 'strong'),
  ('(•ө•)♡', 'bird'),
  ('(✧ω✧)', 'sparkly eyes'),
  ('(；一_一)', 'unimpressed'),
  ('(⁄ ⁄•⁄ω⁄•⁄ ⁄)', 'shy'),
  ('(´｡• ᵕ •｡`)', 'soft'),
  ('ヾ(＾∇＾)', 'hello'),
  ('(^_^)/', 'wave'),
  ('(っ´▽`)っ', 'reaching'),
];

const emoticons = <(String, String)>[
  (':)', 'smile'),
  (':D', 'grin'),
  (';)', 'wink'),
  (':(', 'sad'),
  (':P', 'tongue'),
  (':O', 'surprised'),
  ('<3', 'heart'),
  ('</3', 'broken heart'),
  ('^_^', 'happy'),
  ('-_-', 'annoyed'),
  ('o_O', 'confused'),
  ('xD', 'laughing'),
  (':3', 'cute'),
  ('B)', 'cool'),
  (":'(", 'tears'),
  ('>_<', 'frustrated'),
  ('T_T', 'crying'),
  ('UwU', 'soft'),
];

const unicodeSymbols = <(String, String)>[
  ('✦', 'star'),
  ('✧', 'sparkle'),
  ('★', 'black star'),
  ('☆', 'white star'),
  ('♡', 'heart'),
  ('♥', 'filled heart'),
  ('❀', 'flower'),
  ('✿', 'blossom'),
  ('☾', 'moon'),
  ('☀', 'sun'),
  ('☁', 'cloud'),
  ('❄', 'snowflake'),
  ('☂', 'umbrella'),
  ('♪', 'note'),
  ('♫', 'notes'),
  ('✓', 'check'),
  ('✗', 'cross'),
  ('→', 'arrow'),
  ('⇄', 'switch'),
  ('↺', 'again'),
  ('∞', 'infinity'),
  ('≈', 'about'),
  ('•', 'bullet'),
  ('·', 'dot'),
  ('—', 'em dash'),
  ('…', 'ellipsis'),
  ('§', 'section'),
  ('¶', 'paragraph'),
  ('†', 'dagger'),
  ('◆', 'diamond'),
  ('○', 'circle'),
  ('●', 'filled circle'),
  ('□', 'square'),
  ('■', 'filled square'),
  ('▲', 'triangle'),
  ('⚘', 'flower stem'),
  ('☕', 'tea'),
  ('⌛', 'hourglass'),
  ('✉', 'envelope'),
  ('✎', 'pencil'),
];

/// Tone indicators with their usual meaning.
const toneIndicators = <(String, String, String)>[
  ('/j', 'joking', 'broma'),
  ('/hj', 'half joking', 'medio en broma'),
  ('/srs', 'serious', 'en serio'),
  ('/s', 'sarcastic', 'sarcástico'),
  ('/gen', 'genuine', 'sincero'),
  ('/pos', 'positive', 'positivo'),
  ('/neg', 'negative', 'negativo'),
  ('/neu', 'neutral', 'neutral'),
  ('/lh', 'light-hearted', 'desenfadado'),
  ('/nm', 'not mad', 'no estoy enfadado'),
  ('/nbh', 'nobody here', 'no va por nadie de aquí'),
  ('/nsrs', 'not serious', 'no es en serio'),
  ('/t', 'teasing', 'pinchando'),
  ('/ij', 'inside joke', 'broma interna'),
  ('/ref', 'reference', 'referencia'),
  ('/lyr', 'lyrics', 'letra de canción'),
  ('/rh', 'rhetorical', 'retórico'),
  ('/c', 'copypasta', 'copypasta'),
  ('/m', 'metaphor', 'metáfora'),
  ('/li', 'literal', 'literal'),
  ('/hyp', 'hyperbole', 'exageración'),
  ('/p', 'platonic', 'platónico'),
  ('/r', 'romantic', 'romántico'),
  ('/f', 'fake', 'falso'),
  ('/th', 'threat (joking)', 'amenaza (en broma)'),
  ('/cb', 'clickbait', 'clickbait'),
  ('/q', 'quote', 'cita'),
  ('/info', 'information', 'información'),
];

const _greetings = [
  'Good morning ☀',
  'Hi everyone ♡',
  'Hello hello!',
  'Good night, sleep well ☾',
  'Checking in — how is everyone?',
  'Welcome back!',
  'Hope today is gentle with you.',
  'Hey, just saying hi.',
];
const _responses = [
  'Thank you!',
  'Got it ✓',
  'On it.',
  'That makes sense.',
  'I need a moment to think about this.',
  'Can we talk about this later?',
  'Sounds good to me.',
  'I hear you.',
  'Love that ♡',
  'No pressure at all.',
  'Same here.',
  'Let me check and get back to you.',
];

// ── Decorative text ──────────────────────────────────────────────────────────

String _mapAlpha(String s, int upper, int lower, [int? digit]) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x41 && r <= 0x5A) {
      b.writeCharCode(upper + r - 0x41);
    } else if (r >= 0x61 && r <= 0x7A) {
      b.writeCharCode(lower + r - 0x61);
    } else if (digit != null && r >= 0x30 && r <= 0x39) {
      b.writeCharCode(digit + r - 0x30);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

// Letters missing from some Unicode alphabets live elsewhere.
const _scriptFix = {
  'B': 'ℬ', 'E': 'ℰ', 'F': 'ℱ', 'H': 'ℋ', 'I': 'ℐ', 'L': 'ℒ', 'M': 'ℳ', //
  'R': 'ℛ', 'e': 'ℯ', 'g': 'ℊ', 'o': 'ℴ',
};
const _doubleFix = {
  'C': 'ℂ', 'H': 'ℍ', 'N': 'ℕ', 'P': 'ℙ', 'Q': 'ℚ', 'R': 'ℝ', 'Z': 'ℤ', //
};
const _smallCaps = 'ᴀʙᴄᴅᴇꜰɢʜɪᴊᴋʟᴍɴᴏᴘǫʀꜱᴛᴜᴠᴡxʏᴢ';

String _fix(String s, Map<String, String> fix, String Function(String) f) =>
    [for (final ch in s.split('')) fix[ch] ?? f(ch)].join();

/// Decorative text styles: (id, English name, Spanish name, transform).
final decorativeStyles = <(String, String, String, String Function(String))>[
  ('bold', 'Bold', 'Negrita', (s) => _mapAlpha(s, 0x1D400, 0x1D41A, 0x1D7CE)),
  (
    'italic',
    'Italic',
    'Cursiva',
    (s) => _fix(s, const {'h': 'ℎ'}, (c) => _mapAlpha(c, 0x1D434, 0x1D44E)),
  ),
  (
    'script',
    'Script',
    'Caligráfica',
    (s) => _fix(s, _scriptFix, (c) => _mapAlpha(c, 0x1D49C, 0x1D4B6)),
  ),
  (
    'double',
    'Double-struck',
    'Doble trazo',
    (s) => _fix(s, _doubleFix, (c) => _mapAlpha(c, 0x1D538, 0x1D552, 0x1D7D8)),
  ),
  (
    'mono',
    'Monospace',
    'Monoespaciada',
    (s) => _mapAlpha(s, 0x1D670, 0x1D68A, 0x1D7F6),
  ),
  (
    'small',
    'Small caps',
    'Versalitas',
    (s) => [
      for (final ch in s.split(''))
        RegExp('[a-zA-Z]').hasMatch(ch)
            ? _smallCaps[ch.toLowerCase().codeUnitAt(0) - 0x61]
            : ch,
    ].join(),
  ),
  ('circled', 'Circled', 'En círculos', (s) => _mapAlpha(s, 0x24B6, 0x24D0)),
  ('wide', 'Wide', 'Ancha', (s) => _mapAlpha(s, 0xFF21, 0xFF41, 0xFF10)),
  (
    'strike',
    'Strikethrough',
    'Tachada',
    (s) => [for (final ch in s.split('')) '$ch̶'].join(),
  ),
  ('sparkle', 'Sparkles', 'Destellos', (s) => '✧･ﾟ $s ﾟ･✧'),
  ('hearts', 'Hearts', 'Corazones', (s) => '♡ $s ♡'),
  ('stars', 'Stars', 'Estrellas', (s) => '★彡 $s 彡★'),
];

// ── Custom expressions ───────────────────────────────────────────────────────

enum ExprType {
  phrase('Phrase', 'Frase'),
  greeting('Greeting', 'Saludo'),
  response('Response', 'Respuesta'),
  signature('Signature', 'Firma'),
  other('Other', 'Otro');

  const ExprType(this.en, this.es);
  final String en;
  final String es;
  static ExprType parse(Object? s) =>
      values.where((v) => v.name == s).firstOrNull ?? ExprType.phrase;
}

@immutable
class CustomExpression {
  const CustomExpression(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get text => record.body ?? record.title;
  String get category => record.str('cat') ?? '';
  ExprType get type => ExprType.parse(record.str('type'));
  bool get favorite => record.flag('fav');

  /// Senders this expression is assigned to; empty means everyone.
  List<String> get members => [
    for (final e in (record.fields['members'] as List?) ?? const [])
      if (e != null) '$e',
  ];
}

final customExpressionsProvider = Provider<List<CustomExpression>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(ChatExprKind.expr)).value ?? const [];
  return [for (final r in rows) CustomExpression(r)]
    ..sort((a, b) => a.record.createdAt.compareTo(b.record.createdAt));
});

class ChatExprActions {
  ChatExprActions(this.ref);
  final Ref ref;
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> save({
    CustomExpression? existing,
    required String text,
    required ExprType type,
    String category = '',
    List<String> members = const [],
  }) {
    final f = {'type': type.name, 'cat': category.trim(), 'members': members};
    if (existing == null) {
      return _t.create(
        kind: ChatExprKind.expr,
        title: text.trim().split('\n').first,
        body: text.trim(),
        fields: f,
      );
    }
    return _t.save(
      existing.record
          .copyWith(title: text.trim().split('\n').first, body: text.trim())
          .withFields({...existing.record.fields, ...f}),
    );
  }

  Future<void> setFavorite(CustomExpression e, bool v) =>
      _t.save(e.record.withFields({...e.record.fields, 'fav': v}));

  Future<void> delete(CustomExpression e) => _t.delete(e.id, children: false);

  /// Favourites among built-ins live in chat settings.
  Future<void> toggleBuiltInFavorite(String text) {
    final s = ref.read(chatPlusSettingsProvider).f;
    final list = [
      for (final e in (s['exprFavs'] as List?) ?? const [])
        if (e != null) '$e',
    ];
    list.contains(text) ? list.remove(text) : list.add(text);
    return ref.read(chatPlusActionsProvider).saveSettings({'exprFavs': list});
  }
}

final chatExprActionsProvider = Provider<ChatExprActions>(ChatExprActions.new);

// ── Sheet ────────────────────────────────────────────────────────────────────

Future<void> showExpressionLibrary(
  BuildContext context,
  WidgetRef ref, {
  required String conversationId,
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) =>
      _ExprSheet(conversationId: conversationId, scroll: scroll),
);

class _ExprSheet extends ConsumerStatefulWidget {
  const _ExprSheet({required this.conversationId, required this.scroll});
  final String conversationId;
  final ScrollController scroll;
  @override
  ConsumerState<_ExprSheet> createState() => _ExprSheetState();
}

class _ExprSheetState extends ConsumerState<_ExprSheet> {
  String _tab = 'mine';
  String _q = '';
  final _deco = TextEditingController(text: 'Prism');

  @override
  void dispose() {
    _deco.dispose();
    super.dispose();
  }

  void _insert(String text) {
    final ok = ComposerBridge.insert(widget.conversationId, text);
    Navigator.of(context).pop();
    if (!ok) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Open the conversation to insert it.',
          'Abre la conversación para insertarlo.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(speakingAsProvider);
    final custom = ref.watch(customExpressionsProvider);
    final favs = {
      for (final e
          in (ref.watch(chatPlusSettingsProvider).f['exprFavs'] as List?) ??
              const [])
        '$e',
    };
    final cats = {
      for (final c in custom)
        if (c.category.isNotEmpty) c.category,
    }.toList()..sort();
    final tabs = <(String, String)>[
      ('mine', tr(context, 'Mine', 'Mías')),
      ('fav', tr(context, 'Favorites', 'Favoritas')),
      ('kaomoji', 'Kaomoji'),
      ('emoticons', tr(context, 'Emoticons', 'Emoticonos')),
      ('symbols', tr(context, 'Symbols', 'Símbolos')),
      ('tone', tr(context, 'Tone indicators', 'Indicadores de tono')),
      ('deco', tr(context, 'Decorative text', 'Texto decorativo')),
      ('greet', tr(context, 'Greetings', 'Saludos')),
      ('resp', tr(context, 'Responses', 'Respuestas')),
      for (final c in cats) ('cat:$c', c),
    ];
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Expressions', 'Expresiones'),
          trailing: PrismIconButton(
            icon: Icons.add,
            tooltip: tr(context, 'New expression', 'Nueva expresión'),
            onPressed: () => editExpression(context, ref),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: PrismTextField(
            hintText: tr(context, 'Search', 'Buscar'),
            prefixIcon: const Icon(Icons.search),
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              for (final (id, label) in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PrismChip(
                    label: label,
                    selected: _tab == id,
                    onTap: () => setState(() => _tab = id),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: SectionSwitcher(id: _tab, child: _body(context, me, custom, favs)),
        ),
      ],
    );
  }

  bool _m(String a, [String b = '']) =>
      _q.isEmpty ||
      a.toLowerCase().contains(_q) ||
      b.toLowerCase().contains(_q);

  Widget _grid(List<(String, String)> items, Set<String> favs) {
    final shown = [
      for (final i in items)
        if (_m(i.$1, i.$2)) i,
    ];
    if (shown.isEmpty) return _empty();
    return LayoutBuilder(
      builder: (ctx, box) {
        final n = (box.maxWidth / 150).floor().clamp(2, 6);
        return GridView.count(
          controller: widget.scroll,
          crossAxisCount: n,
          childAspectRatio: 2.1,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final (text, desc) in shown)
              _ExprTile(
                text: text,
                desc: desc,
                favorite: favs.contains(text),
                onTap: () => _insert(text),
                onLongPress: () => ref
                    .read(chatExprActionsProvider)
                    .toggleBuiltInFavorite(text),
              ),
          ],
        );
      },
    );
  }

  Widget _empty() => EmptyState(
    icon: const Icon(Icons.sentiment_satisfied_alt_outlined),
    title: tr(context, 'Nothing here yet', 'Aún no hay nada'),
    subtitle: _tab == 'mine'
        ? tr(
            context,
            'Add your own phrases, greetings and signatures with +. You can assign them to particular senders.',
            'Añade tus frases, saludos y firmas con +. Puedes asignarlas a remitentes concretos.',
          )
        : tr(
            context,
            'Long-press an expression to favorite it.',
            'Mantén pulsada una expresión para marcarla como favorita.',
          ),
  );

  Widget _customList(List<CustomExpression> list) {
    final shown = [
      for (final c in list)
        if (_m(c.text, c.category)) c,
    ];
    if (shown.isEmpty) return _empty();
    final names = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        m.id: m.name,
    };
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final c in shown)
          PrismListRow(
            leading: Icon(
              c.favorite ? Icons.star : _typeIcon(c.type),
              color: c.favorite ? Theme.of(context).colorScheme.primary : null,
            ),
            title: Text(c.text, maxLines: 3, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              [
                tr(context, c.type.en, c.type.es),
                if (c.category.isNotEmpty) c.category,
                if (c.members.isNotEmpty)
                  c.members.map((m) => names[m] ?? '?').join(', '),
              ].join(' · '),
            ),
            onTap: () => _insert(c.text),
            onLongPress: () => _customActions(c),
          ),
      ],
    );
  }

  Future<void> _customActions(CustomExpression c) async {
    final a = ref.read(chatExprActionsProvider);
    await PrismSheet.show<void>(
      context: context,
      title: c.text.split('\n').first,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrismListRow(
            leading: Icon(c.favorite ? Icons.star_border : Icons.star),
            title: Text(
              c.favorite
                  ? tr(ctx, 'Remove from favorites', 'Quitar de favoritas')
                  : tr(ctx, 'Add to favorites', 'Añadir a favoritas'),
            ),
            onTap: () {
              Navigator.of(ctx).pop();
              a.setFavorite(c, !c.favorite);
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.edit_outlined),
            title: Text(tr(ctx, 'Edit', 'Editar')),
            onTap: () {
              Navigator.of(ctx).pop();
              editExpression(context, ref, existing: c);
            },
          ),
          PrismListRow(
            leading: const Icon(Icons.delete_outline),
            title: Text(tr(ctx, 'Delete', 'Eliminar')),
            destructive: true,
            onTap: () {
              Navigator.of(ctx).pop();
              a.delete(c);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    String? me,
    List<CustomExpression> custom,
    Set<String> favs,
  ) {
    switch (_tab) {
      case 'mine':
        // Assigned to the current sender first, then shared ones.
        final mine = [
          for (final c in custom)
            if (me != null && c.members.contains(me)) c,
          for (final c in custom)
            if (c.members.isEmpty) c,
        ];
        return _customList(mine);
      case 'fav':
        final all = <(String, String)>[
          ...kaomoji,
          ...emoticons,
          ...unicodeSymbols,
          for (final t in toneIndicators) (t.$1, t.$2),
          for (final g in [..._greetings, ..._responses]) (g, ''),
        ];
        final builtIn = [
          for (final i in all)
            if (favs.contains(i.$1)) i,
        ];
        final customFav = [
          for (final c in custom)
            if (c.favorite) c,
        ];
        if (builtIn.isEmpty && customFav.isEmpty) return _empty();
        return customFav.isEmpty
            ? _grid(builtIn, favs)
            : builtIn.isEmpty
            ? _customList(customFav)
            : Column(
                children: [
                  Expanded(child: _grid(builtIn, favs)),
                  Expanded(child: _customList(customFav)),
                ],
              );
      case 'kaomoji':
        return _grid(kaomoji, favs);
      case 'emoticons':
        return _grid(emoticons, favs);
      case 'symbols':
        return _grid(unicodeSymbols, favs);
      case 'tone':
        final es = tr(context, 'en', 'es') == 'es';
        return ListView(
          controller: widget.scroll,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            for (final (tag, en, esL) in toneIndicators)
              if (_m(tag, '$en $esL'))
                PrismListRow(
                  dense: true,
                  leading: SizedBox(
                    width: 56,
                    child: Text(
                      tag,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  title: Text(es ? esL : en),
                  trailing: favs.contains(tag)
                      ? const Icon(Icons.star, size: 18)
                      : null,
                  onTap: () => _insert(tag),
                  onLongPress: () => ref
                      .read(chatExprActionsProvider)
                      .toggleBuiltInFavorite(tag),
                ),
          ],
        );
      case 'deco':
        return ListView(
          controller: widget.scroll,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            PrismTextField(
              controller: _deco,
              hintText: tr(context, 'Type something', 'Escribe algo'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                context,
                'Screen readers may read decorative letters one by one. Use them for short accents.',
                'Los lectores de pantalla pueden leer las letras decorativas una a una. Úsalas para detalles cortos.',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (final (_, en, esL, f) in decorativeStyles)
              PrismListRow(
                dense: true,
                title: Text(f(_deco.text.isEmpty ? 'Prism' : _deco.text)),
                subtitle: Text(tr(context, en, esL)),
                onTap: () =>
                    _insert(f(_deco.text.isEmpty ? 'Prism' : _deco.text)),
              ),
          ],
        );
      case 'greet':
        return _grid([for (final g in _greetings) (g, '')], favs);
      case 'resp':
        return _grid([for (final g in _responses) (g, '')], favs);
      default:
        final cat = _tab.substring(4);
        return _customList([
          for (final c in custom)
            if (c.category == cat) c,
        ]);
    }
  }
}

IconData _typeIcon(ExprType t) => switch (t) {
  ExprType.phrase => Icons.short_text,
  ExprType.greeting => Icons.waving_hand_outlined,
  ExprType.response => Icons.reply_outlined,
  ExprType.signature => Icons.draw_outlined,
  ExprType.other => Icons.label_outline,
};

class _ExprTile extends StatelessWidget {
  const _ExprTile({
    required this.text,
    required this.desc,
    required this.favorite,
    required this.onTap,
    required this.onLongPress,
  });
  final String text;
  final String desc;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: desc.isEmpty ? text : '$text, $desc',
      child: Material(
        color: lookFillOf(context, cs.surfaceContainerHigh),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (favorite)
                Positioned(
                  right: 6,
                  top: 4,
                  child: Icon(Icons.star, size: 12, color: cs.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds or edits a custom expression.
Future<void> editExpression(
  BuildContext context,
  WidgetRef ref, {
  CustomExpression? existing,
}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ExprEditor(existing: existing, scroll: scroll),
);

class _ExprEditor extends ConsumerStatefulWidget {
  const _ExprEditor({this.existing, required this.scroll});
  final CustomExpression? existing;
  final ScrollController scroll;
  @override
  ConsumerState<_ExprEditor> createState() => _ExprEditorState();
}

class _ExprEditorState extends ConsumerState<_ExprEditor> {
  late final _text = TextEditingController(text: widget.existing?.text ?? '');
  late final _cat = TextEditingController(
    text: widget.existing?.category ?? '',
  );
  late ExprType _type = widget.existing?.type ?? ExprType.phrase;
  late List<String> _members = [...?widget.existing?.members];

  @override
  void dispose() {
    _text.dispose();
    _cat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final names = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        m.id: m.name,
    };
    return TrackerEditorScaffold(
      title: widget.existing == null
          ? tr(context, 'New expression', 'Nueva expresión')
          : tr(context, 'Edit expression', 'Editar expresión'),
      canSave: _text.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: () async {
        await ref
            .read(chatExprActionsProvider)
            .save(
              existing: widget.existing,
              text: _text.text,
              type: _type,
              category: _cat.text,
              members: _members,
            );
        if (context.mounted) Navigator.of(context).pop();
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: PrismTextField(
            controller: _text,
            hintText: tr(context, 'Text', 'Texto'),
            minLines: 2,
            maxLines: 8,
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in ExprType.values)
                PrismChip(
                  label: tr(context, t.en, t.es),
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: PrismTextField(
            controller: _cat,
            hintText: tr(
              context,
              'Category (optional, makes its own tab)',
              'Categoría (opcional, crea su propia pestaña)',
            ),
          ),
        ),
        const SizedBox(height: 8),
        PrismListRow(
          leading: const Icon(Icons.people_outline),
          title: Text(tr(context, 'Senders', 'Remitentes')),
          subtitle: Text(
            _members.isEmpty
                ? tr(context, 'Everyone', 'Todos')
                : _members.map((m) => names[m] ?? '?').join(', '),
          ),
          showChevron: true,
          onTap: () async {
            final s = await pickMembers(
              context,
              title: tr(context, 'Who uses this?', '¿Quién la usa?'),
              initial: _members.toSet(),
            );
            if (s != null) setState(() => _members = s.toList());
          },
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

bool _registered = false;

void registerChatExpressions() {
  if (_registered) return;
  _registered = true;
  extraChatTools.add(
    ChatTool(
      id: 'expressions',
      category: ToolCategory.expressions,
      en: 'Expression library',
      es: 'Biblioteca de expresiones',
      icon: Icons.emoji_symbols_outlined,
      needsAuthor: false,
      run: (c) => showExpressionLibrary(
        c.context,
        c.ref,
        conversationId: c.conversationId,
      ),
    ),
  );
}
