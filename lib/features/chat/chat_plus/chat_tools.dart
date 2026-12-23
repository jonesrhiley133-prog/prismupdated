import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_editors.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/widgets/empty_state.dart';
import 'package:prism_plurality/shared/widgets/prism_button.dart';
import 'package:prism_plurality/shared/widgets/prism_popup_menu.dart';
import 'package:prism_plurality/shared/widgets/prism_sheet.dart';
import 'package:prism_plurality/shared/widgets/prism_switch_row.dart';
import 'package:prism_plurality/shared/widgets/prism_text_field.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

/// Tool categories, in the order the sheet lists them.
enum ToolCategory {
  interactive('Interactive messages', 'Mensajes interactivos'),
  planning('Planning', 'Planificación'),
  organization('Organization', 'Organización'),
  prism('Prism features', 'Funciones de Prism'),
  creativity('Creativity', 'Creatividad'),
  activities('Games & activities', 'Juegos y actividades'),
  communication('Communication', 'Comunicación'),
  expressions('Personal expressions', 'Expresiones personales'),
  utilities('Utilities', 'Utilidades');

  const ToolCategory(this.en, this.es);
  final String en;
  final String es;
}

/// What a tool knows when it runs.
class ToolContext {
  const ToolContext({
    required this.context,
    required this.ref,
    required this.conversationId,
    required this.authorId,
    this.replyToId,
  });
  final BuildContext context;
  final WidgetRef ref;
  final String conversationId;

  /// The member currently speaking; null when nobody is selected.
  final String? authorId;
  final String? replyToId;
}

class ChatTool {
  const ChatTool({
    required this.id,
    required this.category,
    required this.en,
    required this.es,
    required this.icon,
    required this.run,
    this.needsAuthor = true,
  });
  final String id;
  final ToolCategory category;
  final String en;
  final String es;
  final IconData icon;
  final bool needsAuthor;
  final Future<void> Function(ToolContext c) run;
  String label(BuildContext c) => tr(c, en, es);
}

/// Tools added by other chat modules (scheduling, letters, …) so this file
/// stays free of their imports.
final List<ChatTool> extraChatTools = [];

ToolCategory _cardCategory(CardType t) => switch (t) {
  CardType.poll ||
  CardType.checklist ||
  CardType.decision ||
  CardType.questionnaire ||
  CardType.mood => ToolCategory.interactive,
  CardType.event ||
  CardType.countdown ||
  CardType.announcement => ToolCategory.planning,
  CardType.profile || CardType.contact || CardType.share => ToolCategory.prism,
  _ => ToolCategory.creativity,
};

/// Sends a new card of [type] after its editor is filled in.
Future<void> sendNewCard(ToolContext c, CardType type, {Json? initial}) async {
  final author = c.authorId;
  if (author == null) return;
  final data = await composeCard(c.context, c.ref, type, initial: initial);
  if (data == null || !c.context.mounted) return;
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

List<ChatTool> _cardTools() => [
  for (final t in CardType.values)
    if (editableCard(t) || t == CardType.share)
      ChatTool(
        id: 'card.${t.name}',
        category: _cardCategory(t),
        en: _cardEn[t] ?? t.name,
        es: _cardEs[t] ?? t.name,
        icon: cardTypeIcon(t),
        run: (c) => sendNewCard(c, t),
      ),
];

const _cardEn = {
  CardType.poll: 'Poll',
  CardType.checklist: 'Checklist',
  CardType.decision: 'Decision',
  CardType.event: 'Event invitation',
  CardType.countdown: 'Countdown',
  CardType.mood: 'Mood check-in',
  CardType.note: 'Expandable note',
  CardType.announcement: 'Announcement',
  CardType.quote: 'Quote',
  CardType.greeting: 'Greeting card',
  CardType.profile: 'Profile card',
  CardType.compare: 'Before & after',
  CardType.carousel: 'Image carousel',
  CardType.questionnaire: 'Questionnaire',
  CardType.contact: 'Contact card',
  CardType.memory: 'Memory card',
  CardType.share: 'Share a Prism record',
};
const _cardEs = {
  CardType.poll: 'Encuesta',
  CardType.checklist: 'Lista de tareas',
  CardType.decision: 'Decisión',
  CardType.event: 'Invitación a evento',
  CardType.countdown: 'Cuenta atrás',
  CardType.mood: 'Estado de ánimo',
  CardType.note: 'Nota desplegable',
  CardType.announcement: 'Anuncio',
  CardType.quote: 'Cita',
  CardType.greeting: 'Tarjeta de felicitación',
  CardType.profile: 'Tarjeta de perfil',
  CardType.compare: 'Antes y después',
  CardType.carousel: 'Carrusel de imágenes',
  CardType.questionnaire: 'Cuestionario',
  CardType.contact: 'Tarjeta de contacto',
  CardType.memory: 'Recuerdo',
  CardType.share: 'Compartir un registro de Prism',
};

/// Every tool, in default order.
List<ChatTool> allChatTools() => [..._cardTools(), ...extraChatTools];

// ── Preferences ──────────────────────────────────────────────────────────────

/// Tools-menu preferences: favourites (ordered) and hidden tools, globally,
/// with an optional per-conversation list of hidden tools on top.
@immutable
class ToolPrefs {
  const ToolPrefs({
    this.favorites = const [],
    this.hidden = const {},
    this.convHidden = const {},
  });
  final List<String> favorites;
  final Set<String> hidden;
  final Set<String> convHidden;
  bool isHidden(String id) => hidden.contains(id) || convHidden.contains(id);
}

List<String> _strings(Object? v) =>
    v is List ? [for (final e in v) '$e'] : const [];

final toolPrefsProvider = Provider.family<ToolPrefs, String?>((ref, convId) {
  final s = ref.watch(chatPlusSettingsProvider).f;
  final conv = convId == null
      ? null
      : ref.watch(conversationExtrasForProvider(convId));
  return ToolPrefs(
    favorites: _strings(s['toolFavs']),
    hidden: _strings(s['toolHidden']).toSet(),
    convHidden: _strings(conv?.record.fields['toolsHidden']).toSet(),
  );
});

class ToolPrefActions {
  ToolPrefActions(this.ref);
  final Ref ref;
  ChatPlusActions get _a => ref.read(chatPlusActionsProvider);
  ToolPrefs get _p => ref.read(toolPrefsProvider(null));

  Future<void> setFavorite(String id, bool fav) {
    final list = [..._p.favorites]..remove(id);
    if (fav) list.add(id);
    return _a.saveSettings({'toolFavs': list});
  }

  Future<void> reorderFavorites(List<String> ids) =>
      _a.saveSettings({'toolFavs': ids});

  Future<void> setHidden(String id, bool hidden) {
    final s = {..._p.hidden};
    hidden ? s.add(id) : s.remove(id);
    return _a.saveSettings({'toolHidden': s.toList()});
  }

  Future<void> setHiddenHere(String convId, String id, bool hidden) {
    final s = {...ref.read(toolPrefsProvider(convId)).convHidden};
    hidden ? s.add(id) : s.remove(id);
    return _a.setConvField(convId, 'toolsHidden', s.toList());
  }
}

final toolPrefActionsProvider = Provider<ToolPrefActions>(ToolPrefActions.new);

// ── Sheet ────────────────────────────────────────────────────────────────────

/// Opens the categorised tools menu for a conversation and runs the pick.
Future<void> showChatTools(
  BuildContext context,
  WidgetRef ref, {
  required String conversationId,
  String? replyToId,
}) async {
  final tool = await PrismSheet.showFullScreen<ChatTool>(
    context: context,
    builder: (ctx, scroll) =>
        _ToolsSheet(conversationId: conversationId, scroll: scroll),
  );
  if (tool == null || !context.mounted) return;
  final author = ref.read(speakingAsProvider);
  if (tool.needsAuthor && author == null) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'Choose who is speaking first.',
        'Elige primero quién habla.',
      ),
    );
    return;
  }
  await tool.run(
    ToolContext(
      context: context,
      ref: ref,
      conversationId: conversationId,
      authorId: author,
      replyToId: replyToId,
    ),
  );
}

class _ToolsSheet extends ConsumerStatefulWidget {
  const _ToolsSheet({required this.conversationId, required this.scroll});
  final String conversationId;
  final ScrollController scroll;
  @override
  ConsumerState<_ToolsSheet> createState() => _ToolsSheetState();
}

class _ToolsSheetState extends ConsumerState<_ToolsSheet> {
  String _q = '';
  bool _customize = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(toolPrefsProvider(widget.conversationId));
    final tools = allChatTools();
    final byId = {for (final t in tools) t.id: t};
    final q = _q.trim().toLowerCase();
    bool matches(ChatTool t) =>
        q.isEmpty ||
        t.en.toLowerCase().contains(q) ||
        t.es.toLowerCase().contains(q);

    return Column(
      children: [
        PrismSheetTopBar(
          title: _customize
              ? tr(context, 'Customize tools', 'Personalizar herramientas')
              : tr(context, 'Tools', 'Herramientas'),
          trailing: PrismIconButton(
            icon: _customize ? Icons.check : Icons.tune,
            tooltip: _customize
                ? tr(context, 'Done', 'Listo')
                : tr(context, 'Customize', 'Personalizar'),
            onPressed: () => setState(() => _customize = !_customize),
          ),
        ),
        Expanded(
          child: _customize
              ? _CustomizeList(
                  conversationId: widget.conversationId,
                  tools: tools,
                  prefs: prefs,
                  scroll: widget.scroll,
                )
              : _browse(context, tools, byId, prefs, matches),
        ),
      ],
    );
  }

  Widget _browse(
    BuildContext context,
    List<ChatTool> tools,
    Map<String, ChatTool> byId,
    ToolPrefs prefs,
    bool Function(ChatTool) matches,
  ) {
    final favs = [
      for (final id in prefs.favorites)
        if (byId[id] case final t? when !prefs.isHidden(id) && matches(t)) t,
    ];
    final studio = ref.watch(convStudioProvider(widget.conversationId));
    List<ChatTool> pick(Iterable<String> ids) => [
      for (final id in ids)
        if (byId[id] case final t? when !prefs.isHidden(id) && matches(t)) t,
    ];
    final shortcuts = pick(studio.shortcuts);
    final suggested = pick(
      studio.type.suggested.where((id) => !studio.shortcuts.contains(id)),
    );
    final sections = <(String, List<ChatTool>)>[
      if (shortcuts.isNotEmpty)
        (tr(context, 'Shortcuts here', 'Atajos aquí'), shortcuts),
      if (suggested.isNotEmpty)
        (
          tr(
            context,
            'For this ${studio.type.en}',
            'Para esta ${studio.type.es}',
          ),
          suggested,
        ),
      if (favs.isNotEmpty) (tr(context, 'Favorites', 'Favoritas'), favs),
      for (final cat in ToolCategory.values)
        (
          tr(context, cat.en, cat.es),
          [
            for (final t in tools)
              if (t.category == cat && !prefs.isHidden(t.id) && matches(t)) t,
          ],
        ),
    ].where((s) => s.$2.isNotEmpty).toList();

    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        PrismTextField(
          hintText: tr(context, 'Search tools', 'Buscar herramientas'),
          prefixIcon: const Icon(Icons.search),
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: 8),
        if (sections.isEmpty)
          EmptyState(
            icon: const Icon(Icons.search_off),
            title: tr(context, 'No tools found', 'No hay herramientas'),
            subtitle: tr(
              context,
              'Try another word, or show hidden tools in Customize.',
              'Prueba otra palabra o muestra las ocultas en Personalizar.',
            ),
          ),
        for (final (title, list) in sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (ctx, box) {
              final n = (box.maxWidth / 110).floor().clamp(3, 8);
              final w = (box.maxWidth - 8 * (n - 1)) / n;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in list)
                    _ToolTile(
                      tool: t,
                      width: w,
                      favorite: prefs.favorites.contains(t.id),
                      conversationId: widget.conversationId,
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _ToolTile extends ConsumerWidget {
  const _ToolTile({
    required this.tool,
    required this.favorite,
    required this.conversationId,
    this.width = 104,
  });
  final double width;
  final ChatTool tool;
  final bool favorite;
  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final actions = ref.read(toolPrefActionsProvider);
    return SizedBox(
      width: width,
      child: Material(
        color: lookFillOf(context, cs.surfaceContainerHigh),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).pop(tool),
          onLongPress: () async {
            final v = await showToolActions(context, favorite: favorite);
            switch (v) {
              case 'fav':
                await actions.setFavorite(tool.id, !favorite);
              case 'hideHere':
                await actions.setHiddenHere(conversationId, tool.id, true);
              case 'hide':
                await actions.setHidden(tool.id, true);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(tool.icon, color: cs.primary),
                    if (favorite)
                      Positioned(
                        right: -10,
                        top: -6,
                        child: Icon(Icons.star, size: 12, color: cs.tertiary),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  tool.label(context),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Long-press menu for a tool tile.
Future<String?> showToolActions(
  BuildContext context, {
  required bool favorite,
}) => PrismSheet.show<String>(
  context: context,
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (v, icon, label) in [
        (
          'fav',
          favorite ? Icons.star : Icons.star_border,
          favorite
              ? tr(ctx, 'Remove from favorites', 'Quitar de favoritas')
              : tr(ctx, 'Add to favorites', 'Añadir a favoritas'),
        ),
        (
          'hideHere',
          Icons.visibility_off_outlined,
          tr(ctx, 'Hide in this conversation', 'Ocultar en esta conversación'),
        ),
        ('hide', Icons.block, tr(ctx, 'Hide everywhere', 'Ocultar en todas')),
      ])
        InkWell(
          onTap: () => Navigator.of(ctx).pop(v),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Icon(icon),
                const SizedBox(width: 16),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
    ],
  ),
);

class _CustomizeList extends ConsumerWidget {
  const _CustomizeList({
    required this.conversationId,
    required this.tools,
    required this.prefs,
    required this.scroll,
  });
  final String conversationId;
  final List<ChatTool> tools;
  final ToolPrefs prefs;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.read(toolPrefActionsProvider);
    final byId = {for (final t in tools) t.id: t};
    final favs = [
      for (final id in prefs.favorites)
        if (byId[id] != null) id,
    ];
    final theme = Theme.of(context);
    Widget header(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        s,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverToBoxAdapter(
          child: header(
            tr(
              context,
              'Favorites — drag to reorder',
              'Favoritas — arrastra para ordenar',
            ),
          ),
        ),
        if (favs.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                tr(
                  context,
                  'Long-press a tool or tap its star to pin it here.',
                  'Mantén pulsada una herramienta o toca su estrella.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ),
          )
        else
          SliverReorderableList(
            itemCount: favs.length,
            onReorder: (from, to) {
              final l = [...favs];
              final id = l.removeAt(from);
              l.insert(to > from ? to - 1 : to, id);
              a.reorderFavorites(l);
            },
            itemBuilder: (ctx, i) {
              final t = byId[favs[i]]!;
              return ReorderableDelayedDragStartListener(
                key: ValueKey(t.id),
                index: i,
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(t.icon, color: theme.colorScheme.primary),
                        const SizedBox(width: 16),
                        Expanded(child: Text(t.label(context))),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Icon(Icons.drag_handle),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        for (final cat in ToolCategory.values)
          if (tools.any((t) => t.category == cat)) ...[
            SliverToBoxAdapter(child: header(tr(context, cat.en, cat.es))),
            SliverList.list(
              children: [
                for (final t in tools.where((t) => t.category == cat))
                  _CustomizeRow(
                    tool: t,
                    prefs: prefs,
                    conversationId: conversationId,
                  ),
              ],
            ),
          ],
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}

class _CustomizeRow extends ConsumerWidget {
  const _CustomizeRow({
    required this.tool,
    required this.prefs,
    required this.conversationId,
  });
  final ChatTool tool;
  final ToolPrefs prefs;
  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.read(toolPrefActionsProvider);
    final fav = prefs.favorites.contains(tool.id);
    final hiddenAll = prefs.hidden.contains(tool.id);
    final hiddenHere = prefs.convHidden.contains(tool.id);
    return Row(
      children: [
        const SizedBox(width: 8),
        PrismIconButton(
          icon: fav ? Icons.star : Icons.star_border,
          tooltip: fav
              ? tr(context, 'Remove from favorites', 'Quitar de favoritas')
              : tr(context, 'Add to favorites', 'Añadir a favoritas'),
          onPressed: () => a.setFavorite(tool.id, !fav),
        ),
        Expanded(
          child: PrismSwitchRow(
            title: tool.label(context),
            subtitle: hiddenAll
                ? tr(context, 'Hidden everywhere', 'Oculta en todas')
                : hiddenHere
                ? tr(context, 'Hidden here', 'Oculta aquí')
                : null,
            value: !hiddenAll && !hiddenHere,
            onChanged: (v) async {
              if (v) {
                await a.setHidden(tool.id, false);
                await a.setHiddenHere(conversationId, tool.id, false);
              } else {
                await a.setHiddenHere(conversationId, tool.id, true);
              }
            },
          ),
        ),
        PrismPopupMenu<String>(
          icon: Icons.more_vert,
          items: [
            PrismMenuItem(
              value: hiddenAll ? 'show' : 'hide',
              label: hiddenAll
                  ? tr(context, 'Show everywhere', 'Mostrar en todas')
                  : tr(context, 'Hide everywhere', 'Ocultar en todas'),
              icon: hiddenAll ? Icons.visibility : Icons.block,
            ),
          ],
          onSelected: (v) => a.setHidden(tool.id, v == 'hide'),
        ),
      ],
    );
  }
}
