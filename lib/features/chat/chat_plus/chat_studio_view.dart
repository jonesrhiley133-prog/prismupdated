import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_look_view.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_studio_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_tools.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart'
    show mediaAskText;
import 'package:prism_plurality/features/members/groups_hub/group_sheets.dart'
    show pickMembers;
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart'
    show subsystemsProvider;
import 'package:prism_plurality/shared/ui_kit.dart';

bool _es(BuildContext c) => Localizations.localeOf(c).languageCode == 'es';

/// Opens the Conversation Studio for [conversationId].
Future<void> openConversationStudio(
  BuildContext context,
  String conversationId, {
  String tab = 'general',
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) =>
        ConversationStudioScreen(conversationId: conversationId, tab: tab),
  ),
);

/// Everything about one conversation that isn't its messages: identity,
/// type, tools, look and templates. Uses the regular chat layout; nothing
/// here rearranges the conversation screen.
class ConversationStudioScreen extends ConsumerStatefulWidget {
  const ConversationStudioScreen({
    super.key,
    required this.conversationId,
    this.tab = 'general',
  });
  final String conversationId;
  final String tab;

  @override
  ConsumerState<ConversationStudioScreen> createState() =>
      _ConversationStudioScreenState();
}

class _ConversationStudioScreenState
    extends ConsumerState<ConversationStudioScreen> {
  late String _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    final id = widget.conversationId;
    final conv = ref.watch(conversationByIdProvider(id)).value;
    final body = switch (_tab) {
      'tools' => _ToolsTab(id),
      'look' => _LookTab(id),
      'templates' => ChatTemplatesList(applyTo: id),
      _ => _GeneralTab(id, conv),
    };
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Conversation Studio', 'Estudio de conversación'),
        showBackButton: true,
      ),
      body: TabScrollReset(
        id: _tab,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
          children: [
            PrismSegmentedControl<String>(
              segments: [
                PrismSegment(
                  value: 'general',
                  label: tr(context, 'General', 'General'),
                ),
                PrismSegment(
                  value: 'tools',
                  label: tr(context, 'Tools', 'Herramientas'),
                ),
                PrismSegment(
                  value: 'look',
                  label: tr(context, 'Look', 'Aspecto'),
                ),
                PrismSegment(
                  value: 'templates',
                  label: tr(context, 'Templates', 'Plantillas'),
                ),
              ],
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
            ),
            const SizedBox(height: 12),
            SectionSwitcher(id: _tab, child: body),
          ],
        ),
      ),
    );
  }
}

Widget _header(BuildContext context, String t) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
  child: Text(
    t,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  ),
);

// ── General ──────────────────────────────────────────────────────────────────

class _GeneralTab extends ConsumerWidget {
  const _GeneralTab(this.id, this.conv);
  final String id;
  final Conversation? conv;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(convStudioProvider(id));
    final cx = ref.watch(conversationExtrasForProvider(id));
    final studio = ref.read(chatStudioActionsProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final members = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        if (!m.isDeleted) m.id: m,
    };
    final groups = ref.watch(allGroupsProvider).value ?? const [];
    final subs = ref.watch(subsystemsProvider);
    final theme = Theme.of(context);
    final type = s.type;
    final es = _es(context);
    final c = conv;

    Future<void> editText(
      String key,
      String title,
      String? cur,
      int lines,
    ) async {
      final v = await mediaAskText(
        context,
        title: title,
        initial: cur ?? '',
        maxLines: lines,
      );
      if (v != null) {
        await studio.setFields(id, {key: v.trim().isEmpty ? null : v.trim()});
      }
    }

    Widget textRow(
      IconData icon,
      String key,
      String title,
      String? value,
      String hint, {
      int lines = 3,
    }) => PrismListRow(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(
        value ?? hint,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: value == null
            ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
            : null,
      ),
      showChevron: true,
      onTap: () => editText(key, title, value, lines),
    );

    final participants = [
      for (final pid in c?.participantIds ?? const <String>[])
        if (members[pid] case final m?) m,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, tr(context, 'Identity', 'Identidad')),
        PrismListRow(
          leading: Text(
            cx?.icon ?? c?.emoji ?? '💬',
            style: const TextStyle(fontSize: 24),
          ),
          title: Text(tr(context, 'Name', 'Nombre')),
          subtitle: Text(
            cx?.customName ?? c?.title ?? tr(context, 'Untitled', 'Sin título'),
          ),
          showChevron: true,
          enabled: c != null && !c.isDirectMessage,
          onTap: () async {
            final v = await mediaAskText(
              context,
              title: tr(
                context,
                'Conversation name',
                'Nombre de la conversación',
              ),
              initial: c?.title ?? '',
            );
            if (v == null || v.trim().isEmpty) return;
            await ref
                .read(chatNotifierProvider.notifier)
                .updateConversation(id, title: v.trim());
            if (context.mounted) _reportError(context, ref);
          },
        ),
        PrismListRow(
          leading: const Icon(Icons.emoji_emotions_outlined),
          title: Text(tr(context, 'Icon', 'Icono')),
          subtitle: Text(c?.emoji ?? tr(context, 'None', 'Ninguno')),
          showChevron: true,
          onTap: () async {
            final v = await mediaAskText(
              context,
              title: tr(context, 'Icon (an emoji)', 'Icono (un emoji)'),
              initial: c?.emoji ?? '',
            );
            if (v == null) return;
            final e = v.trim();
            await ref
                .read(chatNotifierProvider.notifier)
                .updateConversation(
                  id,
                  emoji: e.isEmpty ? null : e,
                  clearEmoji: e.isEmpty,
                );
            if (context.mounted) _reportError(context, ref);
          },
        ),
        PrismListRow(
          leading: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: s.accent == null ? null : Color(s.accent!),
              shape: BoxShape.circle,
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
          ),
          title: Text(tr(context, 'Accent colour', 'Color de acento')),
          subtitle: Text(
            s.accent == null
                ? tr(context, 'Theme colour', 'Color del tema')
                : tr(
                    context,
                    'Shown in the chat list and header',
                    'Se ve en la lista y la cabecera',
                  ),
          ),
          trailing: s.accent == null
              ? null
              : PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Clear', 'Quitar'),
                  onPressed: () => studio.setFields(id, {'accent': null}),
                ),
          onTap: () async {
            final p = await showPrismColorPicker(
              context: context,
              initial: s.accent == null
                  ? theme.colorScheme.primary
                  : Color(s.accent!),
              title: tr(context, 'Accent colour', 'Color de acento'),
            );
            if (p != null) await studio.setFields(id, {'accent': p.toARGB32()});
          },
        ),
        textRow(
          Icons.notes,
          'desc',
          tr(context, 'Description', 'Descripción'),
          s.description ?? c?.description,
          tr(
            context,
            'What this conversation is',
            'De qué va esta conversación',
          ),
        ),
        textRow(
          Icons.flag_outlined,
          'purpose',
          tr(context, 'Purpose', 'Propósito'),
          s.purpose,
          tr(context, 'Why it exists', 'Para qué existe'),
        ),
        textRow(
          Icons.waving_hand_outlined,
          'welcome',
          tr(context, 'Welcome message', 'Mensaje de bienvenida'),
          s.welcome,
          tr(
            context,
            'Shown when the conversation is empty',
            'Se muestra cuando la conversación está vacía',
          ),
        ),
        textRow(
          Icons.rule,
          'guidelines',
          tr(context, 'Guidelines', 'Normas'),
          s.guidelines,
          tr(context, 'Gentle house rules', 'Normas de la casa, con cariño'),
          lines: 6,
        ),
        _header(context, tr(context, 'Type', 'Tipo')),
        PrismListRow(
          leading: Icon(type.icon),
          title: Text(es ? type.es : type.en),
          subtitle: Text(es ? type.descEs : type.descEn),
          showChevron: true,
          onTap: () => pickConversationType(context, ref, id),
        ),
        _header(context, tr(context, 'People', 'Personas')),
        PrismListRow(
          leading: const Icon(Icons.group_outlined),
          title: Text(tr(context, 'Participants', 'Participantes')),
          subtitle: Text(
            c?.includesAllMembers == true
                ? tr(context, 'Everyone', 'Todos')
                : participants.isEmpty
                ? tr(context, 'None', 'Nadie')
                : participants
                      .map((m) => m.effectiveName(preferDisplayName: prefer))
                      .join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          showChevron: c != null && !c.isDirectMessage && !c.includesAllMembers,
          enabled: c != null && !c.isDirectMessage && !c.includesAllMembers,
          onTap: () async {
            final before = c!.participantIds.toSet();
            final picked = await pickMembers(
              context,
              title: tr(context, 'Participants', 'Participantes'),
              initial: before,
            );
            if (picked == null || picked.isEmpty) return;
            final n = ref.read(chatNotifierProvider.notifier);
            final add = picked.difference(before).toList();
            if (add.isNotEmpty) await n.addParticipants(id, add);
            for (final r in before.difference(picked)) {
              await n.removeParticipant(id, r);
            }
            if (context.mounted) _reportError(context, ref);
          },
        ),
        PrismSelect<String?>(
          labelText: tr(context, 'Default sender', 'Remitente predeterminado'),
          value: cx?.defaultSender,
          items: [
            PrismSelectItem(
              value: null,
              label: tr(context, 'Whoever is fronting', 'Quien esté al frente'),
            ),
            for (final m
                in participants.isEmpty
                    ? members.values.toList()
                    : participants)
              PrismSelectItem(
                value: m.id,
                label:
                    '${m.emoji} ${m.effectiveName(preferDisplayName: prefer)}',
              ),
          ],
          onChanged: (v) => studio.setFields(id, {'sender': v}),
        ),
        if (groups.isNotEmpty) ...[
          _header(context, tr(context, 'Linked groups', 'Grupos vinculados')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in groups)
                PrismChip(
                  label: '${g.emoji ?? ''} ${g.name}'.trim(),
                  selected: s.groups.contains(g.id),
                  onTap: () =>
                      studio.setFields(id, {'groups': _toggle(s.groups, g.id)}),
                ),
            ],
          ),
        ],
        if (subs.isNotEmpty) ...[
          _header(
            context,
            tr(context, 'Linked subsystems', 'Subsistemas vinculados'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in subs)
                PrismChip(
                  label: r.title,
                  selected: s.subsystems.contains(r.id),
                  onTap: () => studio.setFields(id, {
                    'subsystems': _toggle(s.subsystems, r.id),
                  }),
                ),
            ],
          ),
        ],
        if (groups.isNotEmpty || subs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              tr(
                context,
                'Links are labels for finding this chat; they don’t add or remove anyone.',
                'Los vínculos sirven para encontrar este chat; no añaden ni quitan a nadie.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

List<String> _toggle(List<String> l, String v) =>
    l.contains(v) ? [...l.where((x) => x != v)] : [...l, v];

void _reportError(BuildContext context, WidgetRef ref) {
  final st = ref.read(chatNotifierProvider);
  if (st.hasError && context.mounted) {
    PrismToast.error(context, message: '${st.error}');
  }
}

/// Lets the user change a conversation's type. Messages are always kept.
Future<void> pickConversationType(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final cur = ref.read(convStudioProvider(id)).type;
  final es = _es(context);
  final t = await PrismSheet.show<ConvType>(
    context: context,
    title: tr(context, 'Conversation type', 'Tipo de conversación'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            tr(
              ctx,
              'Types suggest tools. The layout stays the same and every message is kept.',
              'Los tipos sugieren herramientas. El diseño no cambia y se conservan todos los mensajes.',
            ),
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
        ),
        for (final v in ConvType.values)
          PrismListRow(
            leading: Icon(v.icon),
            title: Text(es ? v.es : v.en),
            subtitle: Text(es ? v.descEs : v.descEn),
            selected: v == cur,
            dense: true,
            onTap: () => Navigator.of(ctx).pop(v),
          ),
      ],
    ),
  );
  if (t == null || t == cur) return;
  await ref.read(chatStudioActionsProvider).setType(id, t);
  if (context.mounted) {
    PrismToast.show(
      context,
      message: tr(
        context,
        'Now a ${t.en}. Messages kept.',
        'Ahora es ${t.es}. Mensajes conservados.',
      ),
    );
  }
}

// ── Tools ────────────────────────────────────────────────────────────────────

class _ToolsTab extends ConsumerWidget {
  const _ToolsTab(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(convStudioProvider(id));
    final cx = ref.watch(conversationExtrasForProvider(id));
    final studio = ref.read(chatStudioActionsProvider);
    final es = _es(context);
    final tools = {for (final t in allChatTools()) t.id: t};
    final hidden = {
      for (final x in (cx?.record.fields['toolsHidden'] as List?) ?? const [])
        '$x',
    };
    final shortcuts = [
      for (final x in s.shortcuts)
        if (tools.containsKey(x)) x,
    ];
    final suggested = [
      for (final x in s.type.suggested)
        if (tools.containsKey(x) && !shortcuts.contains(x)) x,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, tr(context, 'Features', 'Funciones')),
        for (final f in ConvFeature.values)
          PrismSwitchRow(
            title: es ? f.es : f.en,
            value: s.allows(f),
            onChanged: (v) => studio.setFeature(id, f, v),
          ),
        _header(context, tr(context, 'Shortcuts', 'Atajos')),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            tr(
              context,
              'Shortcuts sit at the top of the tools menu in this conversation. Drag to reorder.',
              'Los atajos van arriba del menú de herramientas en esta conversación. Arrastra para ordenar.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (shortcuts.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              tr(
                context,
                'No shortcuts yet — star a tool below.',
                'Aún no hay atajos: marca una herramienta abajo.',
              ),
            ),
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (a, b) {
              final l = [...shortcuts];
              final x = l.removeAt(a);
              l.insert(b, x);
              studio.setFields(id, {'shortcuts': l, 'toolOrder': l});
            },
            children: [
              for (var i = 0; i < shortcuts.length; i++)
                PrismListRow(
                  key: ValueKey(shortcuts[i]),
                  dense: true,
                  leading: ReorderableDragStartListener(
                    index: i,
                    child: const Icon(Icons.drag_indicator),
                  ),
                  title: Text(tools[shortcuts[i]]!.label(context)),
                  trailing: PrismIconButton(
                    icon: Icons.star,
                    tooltip: tr(context, 'Remove shortcut', 'Quitar atajo'),
                    onPressed: () => studio.setFields(id, {
                      'shortcuts': _toggle(shortcuts, shortcuts[i]),
                    }),
                  ),
                ),
            ],
          ),
        if (suggested.isNotEmpty) ...[
          _header(
            context,
            tr(context, 'Suggested for this type', 'Sugeridas para este tipo'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final x in suggested)
                PrismChip(
                  label: '+ ${tools[x]!.label(context)}',
                  selected: false,
                  onTap: () => studio.setFields(id, {
                    'shortcuts': [...shortcuts, x],
                  }),
                ),
            ],
          ),
        ],
        _header(context, tr(context, 'All tools', 'Todas las herramientas')),
        for (final cat in ToolCategory.values) ...[
          if (tools.values.any((t) => t.category == cat))
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
              child: Text(
                es ? cat.es : cat.en,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          for (final t in tools.values.where((t) => t.category == cat))
            PrismListRow(
              dense: true,
              leading: Icon(t.icon, size: 20),
              title: Text(t.label(context)),
              subtitle: hidden.contains(t.id)
                  ? Text(tr(context, 'Hidden here', 'Oculta aquí'))
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrismIconButton(
                    icon: shortcuts.contains(t.id)
                        ? Icons.star
                        : Icons.star_border,
                    tooltip: tr(context, 'Shortcut', 'Atajo'),
                    onPressed: () => studio.setFields(id, {
                      'shortcuts': _toggle(shortcuts, t.id),
                    }),
                  ),
                  PrismIconButton(
                    icon: hidden.contains(t.id)
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    tooltip: tr(context, 'Show or hide', 'Mostrar u ocultar'),
                    onPressed: () => studio.setFields(id, {
                      'toolsHidden': _toggle(hidden.toList(), t.id),
                    }),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

// ── Look ─────────────────────────────────────────────────────────────────────

class _LookTab extends ConsumerWidget {
  const _LookTab(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cx = ref.watch(conversationExtrasForProvider(id));
    final global = ref.watch(chatLookProvider(null));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Only this conversation. Leave everything on Inherit to keep the look of all your chats.',
            'Solo esta conversación. Deja todo en Heredar para mantener el aspecto de todos tus chats.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        ChatAppearanceEditor(
          look: cx?.appearance ?? const {},
          presetId: cx?.presetId,
          inherited: global,
          onChanged: (look, preset) =>
              ref.read(chatStudioActionsProvider).setFields(id, {
                'look': look.isEmpty ? null : look,
                'preset': preset,
              }),
        ),
      ],
    );
  }
}

// ── Templates ────────────────────────────────────────────────────────────────

/// Standalone templates manager (from chat settings).
class ChatTemplatesScreen extends StatelessWidget {
  const ChatTemplatesScreen({super.key});
  @override
  Widget build(BuildContext context) => PrismPageScaffold(
    topBar: PrismTopBar(
      title: tr(
        context,
        'Conversation templates',
        'Plantillas de conversación',
      ),
      showBackButton: true,
    ),
    body: ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
      children: const [ChatTemplatesList()],
    ),
  );
}

/// The template library. With [applyTo] it also offers to save the
/// conversation as a template and to apply one to it.
class ChatTemplatesList extends ConsumerStatefulWidget {
  const ChatTemplatesList({super.key, this.applyTo});
  final String? applyTo;
  @override
  ConsumerState<ChatTemplatesList> createState() => _ChatTemplatesListState();
}

class _ChatTemplatesListState extends ConsumerState<ChatTemplatesList> {
  String _cat = 'all';

  ChatStudioActions get _a => ref.read(chatStudioActionsProvider);

  Future<void> _saveCurrent() async {
    final id = widget.applyTo!;
    final conv = ref.read(conversationByIdProvider(id)).value;
    final name = await mediaAskText(
      context,
      title: tr(context, 'Template name', 'Nombre de la plantilla'),
      initial: conv?.title ?? '',
    );
    if (name == null || !mounted) return;
    final config = conversationConfig(
      ref.read(conversationExtrasForProvider(id)),
    );
    await _a.saveTemplate(name: name, category: 'custom', config: config);
    if (mounted) {
      PrismToast.show(
        context,
        message: tr(context, 'Template saved', 'Plantilla guardada'),
      );
    }
  }

  Future<void> _newBlank() async {
    final name = await mediaAskText(
      context,
      title: tr(context, 'New template', 'Nueva plantilla'),
    );
    if (name == null) return;
    await _a.saveTemplate(
      name: name,
      category: 'custom',
      config: const {'type': 'standard'},
    );
  }

  Future<void> _import() async {
    final json = await mediaAskText(
      context,
      title: tr(context, 'Paste a template', 'Pega una plantilla'),
      hint: '{"format": "prism.chat-template", …}',
      maxLines: 8,
    );
    if (json == null || json.trim().isEmpty || !mounted) return;
    try {
      await _a.importJson(json.trim());
      if (mounted) {
        PrismToast.show(
          context,
          message: tr(context, 'Template imported', 'Plantilla importada'),
        );
      }
    } on FormatException catch (e) {
      if (mounted) PrismToast.error(context, message: e.message);
    } catch (_) {
      if (mounted) {
        PrismToast.error(
          context,
          message: tr(
            context,
            'That isn’t a template',
            'Eso no es una plantilla',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = _es(context);
    final all = ref.watch(convTemplatesProvider(es));
    final shown = switch (_cat) {
      'all' => all,
      'fav' => all.where((t) => t.favorite).toList(),
      _ => all.where((t) => t.category == _cat).toList(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.applyTo != null)
              PrismButton(
                label: tr(
                  context,
                  'Save this chat as template',
                  'Guardar este chat como plantilla',
                ),
                icon: Icons.save_outlined,
                density: PrismControlDensity.compact,
                tone: PrismButtonTone.filled,
                onPressed: _saveCurrent,
              ),
            PrismButton(
              label: tr(context, 'New', 'Nueva'),
              icon: Icons.add,
              density: PrismControlDensity.compact,
              onPressed: _newBlank,
            ),
            PrismButton(
              label: tr(context, 'Import', 'Importar'),
              icon: Icons.file_download_outlined,
              density: PrismControlDensity.compact,
              onPressed: _import,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (v, en, sp) in [
                ('all', 'All', 'Todas'),
                ('fav', 'Favorites', 'Favoritas'),
                ...templateCategories,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PrismChip(
                    label: es ? sp : en,
                    selected: _cat == v,
                    onTap: () => setState(() => _cat = v),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          EmptyState(
            icon: const Icon(Icons.dashboard_customize_outlined),
            title: tr(context, 'Nothing here yet', 'Aún no hay nada'),
            subtitle: tr(
              context,
              'Save a conversation as a template to reuse its setup.',
              'Guarda una conversación como plantilla para reutilizarla.',
            ),
          ),
        for (final t in shown)
          PrismListRow(
            leading: Icon(t.type.icon),
            title: Text(
              t.favorite ? '★ ${t.name}' : t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                es ? t.type.es : t.type.en,
                if (t.builtIn) tr(context, 'Built-in', 'Incluida'),
                if (t.config['purpose'] case final String p) p,
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            showChevron: true,
            onTap: () => _actions(t),
          ),
      ],
    );
  }

  Future<void> _actions(ConvTemplate t) async {
    final to = widget.applyTo;
    final es = _es(context);
    final pick = await PrismSheet.show<String>(
      context: context,
      title: t.name,
      builder: (ctx) {
        Widget row(
          String v,
          IconData i,
          String en,
          String sp, {
          bool d = false,
        }) => PrismListRow(
          leading: Icon(i),
          title: Text(tr(ctx, en, sp)),
          destructive: d,
          dense: true,
          onTap: () => Navigator.of(ctx).pop(v),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                [
                  es ? t.type.descEs : t.type.descEn,
                  if (t.config['welcome'] case final String w) '“$w”',
                ].join('\n'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
            if (to != null)
              row(
                'apply',
                Icons.check_circle_outline,
                'Apply to this conversation',
                'Aplicar a esta conversación',
              ),
            row('dup', Icons.copy_all_outlined, 'Duplicate', 'Duplicar'),
            if (!t.builtIn) ...[
              row('rename', Icons.edit_outlined, 'Rename', 'Renombrar'),
              row('cat', Icons.category_outlined, 'Category', 'Categoría'),
              row(
                'fav',
                t.favorite ? Icons.star : Icons.star_border,
                t.favorite ? 'Remove from favorites' : 'Add to favorites',
                t.favorite ? 'Quitar de favoritas' : 'Añadir a favoritas',
              ),
              if (to != null)
                row(
                  'update',
                  Icons.sync,
                  'Update from this conversation',
                  'Actualizar desde esta conversación',
                ),
            ],
            row(
              'export',
              Icons.ios_share,
              'Share (settings only)',
              'Compartir (solo ajustes)',
            ),
            row('copy', Icons.copy, 'Copy as text', 'Copiar como texto'),
            if (!t.builtIn) ...[
              row('reset', Icons.restart_alt, 'Reset', 'Restablecer'),
              row(
                'delete',
                Icons.delete_outline,
                'Delete',
                'Eliminar',
                d: true,
              ),
            ],
          ],
        );
      },
    );
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'apply':
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Apply “${t.name}”?', '¿Aplicar «${t.name}»?'),
          message: tr(
            context,
            'Replaces this conversation’s type, tools and look. Messages, people and attachments stay as they are.',
            'Reemplaza el tipo, las herramientas y el aspecto. Los mensajes, las personas y los adjuntos no cambian.',
          ),
          confirmLabel: tr(context, 'Apply', 'Aplicar'),
        );
        if (!ok) return;
        await _a.apply(to!, t.config);
        if (mounted) {
          PrismToast.show(context, message: tr(context, 'Applied', 'Aplicada'));
        }
      case 'dup':
        await _a.duplicate(
          t,
          name: '${t.name} ${tr(context, '(copy)', '(copia)')}',
        );
      case 'rename':
        final v = await mediaAskText(
          context,
          title: tr(context, 'Rename', 'Renombrar'),
          initial: t.name,
        );
        if (v != null && v.trim().isNotEmpty) await _a.rename(t, v);
      case 'cat':
        final c = await PrismSheet.show<String>(
          context: context,
          title: tr(context, 'Category', 'Categoría'),
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (v, en, sp) in templateCategories)
                PrismListRow(
                  title: Text(es ? sp : en),
                  selected: t.category == v,
                  dense: true,
                  onTap: () => Navigator.of(ctx).pop(v),
                ),
            ],
          ),
        );
        if (c != null) await _a.setCategory(t, c);
      case 'fav':
        await _a.setFavorite(t, !t.favorite);
      case 'update':
        await _a.updateConfig(
          t,
          conversationConfig(ref.read(conversationExtrasForProvider(to!))),
        );
      case 'export':
        await SharePlus.instance.share(
          ShareParams(text: exportTemplateJson(t), subject: t.name),
        );
      case 'copy':
        await Clipboard.setData(ClipboardData(text: exportTemplateJson(t)));
        if (mounted) {
          PrismToast.show(context, message: tr(context, 'Copied', 'Copiada'));
        }
      case 'reset':
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Reset template?', '¿Restablecer plantilla?'),
          message: tr(
            context,
            'Puts its settings back to where it started.',
            'Devuelve sus ajustes a como empezaron.',
          ),
          confirmLabel: tr(context, 'Reset', 'Restablecer'),
        );
        if (ok) await _a.reset(t);
      case 'delete':
        final ok = await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete “${t.name}”?', '¿Eliminar «${t.name}»?'),
          message: tr(
            context,
            'Conversations that used it keep their settings.',
            'Las conversaciones que la usaron conservan sus ajustes.',
          ),
          confirmLabel: tr(context, 'Delete', 'Eliminar'),
          destructive: true,
        );
        if (ok) await _a.delete(t);
    }
  }
}

bool _studioToolsRegistered = false;

/// Adds Studio shortcuts to the tools menu.
void registerChatStudioTools() {
  if (_studioToolsRegistered) return;
  _studioToolsRegistered = true;
  extraChatTools.addAll([
    ChatTool(
      id: 'studio',
      category: ToolCategory.utilities,
      en: 'Conversation Studio',
      es: 'Estudio de conversación',
      icon: Icons.tune,
      needsAuthor: false,
      run: (c) => openConversationStudio(c.context, c.conversationId),
    ),
    ChatTool(
      id: 'studio.type',
      category: ToolCategory.utilities,
      en: 'Change conversation type',
      es: 'Cambiar tipo de conversación',
      icon: Icons.category_outlined,
      needsAuthor: false,
      run: (c) => pickConversationType(c.context, c.ref, c.conversationId),
    ),
  ]);
}
