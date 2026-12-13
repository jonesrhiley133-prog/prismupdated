import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_plus_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_loading_state.dart';

/// One message as the index sees it.
@immutable
class IndexEntry {
  const IndexEntry(
    this.message, {
    this.mediaTypes = const {},
    this.cardType,
    this.pinned = false,
    this.saved = false,
    this.bookmark,
  });
  final ChatMessage message;
  final Set<String> mediaTypes;
  final String? cardType;
  final bool pinned;
  final bool saved;
  final String? bookmark;
}

/// A conversation's messages grouped for browsing. Newest first everywhere.
@immutable
class ConversationIndex {
  const ConversationIndex(this.entries);
  final List<IndexEntry> entries;

  bool get isEmpty => entries.isEmpty;

  /// year → month → entries.
  Map<int, Map<int, List<IndexEntry>>> get byMonth {
    final out = <int, Map<int, List<IndexEntry>>>{};
    for (final e in entries) {
      final t = e.message.timestamp.toLocal();
      ((out[t.year] ??= {})[t.month] ??= []).add(e);
    }
    return out;
  }

  Map<String, List<IndexEntry>> _group(Iterable<(String, IndexEntry)> it) {
    final out = <String, List<IndexEntry>>{};
    for (final (k, e) in it) {
      (out[k] ??= []).add(e);
    }
    return Map.fromEntries(
      out.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length)),
    );
  }

  Map<String, List<IndexEntry>> get bySender => _group([
    for (final e in entries)
      if (e.message.authorId case final a?) (a, e),
  ]);

  Map<String, List<IndexEntry>> get byMedia => _group([
    for (final e in entries)
      for (final t in e.mediaTypes) (t, e),
  ]);

  Map<String, List<IndexEntry>> get byCard => _group([
    for (final e in entries)
      if (e.cardType case final c?) (c, e),
  ]);

  List<IndexEntry> get pinned => [...entries.where((e) => e.pinned)];
  List<IndexEntry> get saved => [...entries.where((e) => e.saved)];
  List<IndexEntry> get bookmarked => [
    ...entries.where((e) => e.bookmark != null),
  ];
}

/// Builds the index from plain data, so it can be tested without a database.
ConversationIndex buildConversationIndex(
  List<ChatMessage> messages, {
  Map<String, MessageExtras> extras = const {},
  Map<String, Set<String>> mediaByMessage = const {},
}) {
  final list = [
    for (final m in messages)
      if (!m.isSystemMessage)
        IndexEntry(
          m,
          mediaTypes: mediaByMessage[m.id] ?? const {},
          cardType: parseCardContent(m.content)?.type,
          pinned: extras[m.id]?.pinned ?? false,
          saved: extras[m.id]?.saved ?? false,
          bookmark: extras[m.id]?.bookmark,
        ),
  ]..sort((a, b) => b.message.timestamp.compareTo(a.message.timestamp));
  return ConversationIndex(list);
}

final _indexProvider = FutureProvider.autoDispose
    .family<ConversationIndex, String>((ref, convId) async {
      final msgs = await ref
          .read(chatMessageRepositoryProvider)
          .getMessagesForConversation(convId);
      final repo = ref.read(mediaAttachmentRepositoryProvider);
      final media = <String, Set<String>>{};
      for (final m in msgs) {
        final a = await repo.getForMessage(m.id);
        if (a.isNotEmpty) media[m.id] = {for (final x in a) x.mediaType};
      }
      final extras = ref.watch(messageExtrasProvider);
      return buildConversationIndex(
        msgs,
        extras: {
          for (final x in extras.values)
            if (x.conversationId == convId) x.messageId: x,
        },
        mediaByMessage: media,
      );
    });

/// Opens the index; returns the id of a message the user chose to jump to.
Future<String?> openConversationIndex(BuildContext context, String convId) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ConversationIndexScreen(conversationId: convId),
      ),
    );

class ConversationIndexScreen extends ConsumerStatefulWidget {
  const ConversationIndexScreen({super.key, required this.conversationId});
  final String conversationId;
  @override
  ConsumerState<ConversationIndexScreen> createState() =>
      _ConversationIndexScreenState();
}

class _ConversationIndexScreenState
    extends ConsumerState<ConversationIndexScreen> {
  String _tab = 'dates';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_indexProvider(widget.conversationId));
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final names = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        m.id: '${m.emoji} ${m.effectiveName(preferDisplayName: prefer)}',
    };
    final locale = Localizations.localeOf(context).toLanguageTag();
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Conversation index', 'Índice de la conversación'),
        showBackButton: true,
      ),
      body: TabScrollReset(
        id: _tab,
        child: async.when(
        loading: () => const PrismLoadingState(),
        error: (e, _) => Center(child: Text('$e')),
        data: (ix) {
          final rows = <Widget>[];
          void group(
            String label,
            List<IndexEntry> list, {
            Widget? leading,
            String? subtitle,
          }) => rows.add(
            PrismListRow(
              leading: leading,
              title: Text(label),
              subtitle: subtitle == null ? null : Text(subtitle),
              trailing: Text('${list.length}'),
              showChevron: true,
              onTap: () => _showEntries(label, list, names, locale),
            ),
          );
          switch (_tab) {
            case 'dates':
              final ym = ix.byMonth;
              for (final y in ym.keys.toList()..sort((a, b) => b - a)) {
                rows.add(_yearHeader(context, '$y'));
                final months = ym[y]!;
                for (final mo in months.keys.toList()..sort((a, b) => b - a)) {
                  group(
                    DateFormat.MMMM(locale).format(DateTime(y, mo)),
                    months[mo]!,
                    leading: const Icon(Icons.calendar_month_outlined),
                  );
                }
              }
            case 'people':
              for (final e in ix.bySender.entries) {
                group(names[e.key] ?? '—', e.value);
              }
            case 'media':
              for (final e in ix.byMedia.entries) {
                group(
                  _mediaLabel(context, e.key),
                  e.value,
                  leading: Icon(_mediaIcon(e.key)),
                );
              }
              for (final e in ix.byCard.entries) {
                group(
                  _cardLabel(e.key),
                  e.value,
                  leading: const Icon(Icons.dashboard_outlined),
                  subtitle: tr(context, 'Interactive', 'Interactivo'),
                );
              }
            case 'marked':
              group(
                tr(context, 'Pinned', 'Fijados'),
                ix.pinned,
                leading: const Icon(Icons.push_pin_outlined),
              );
              group(
                tr(context, 'Saved', 'Guardados'),
                ix.saved,
                leading: const Icon(Icons.bookmark_outline),
              );
              final labels = <String, List<IndexEntry>>{};
              for (final e in ix.bookmarked) {
                (labels[e.bookmark!] ??= []).add(e);
              }
              for (final e in labels.entries) {
                group(e.key, e.value, leading: const Icon(Icons.label_outline));
              }
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24 + NavBarInset.of(context),
            ),
            children: [
              PrismSegmentedControl<String>(
                segments: [
                  PrismSegment(
                    value: 'dates',
                    label: tr(context, 'Dates', 'Fechas'),
                  ),
                  PrismSegment(
                    value: 'people',
                    label: tr(context, 'People', 'Personas'),
                  ),
                  PrismSegment(
                    value: 'media',
                    label: tr(context, 'Types', 'Tipos'),
                  ),
                  PrismSegment(
                    value: 'marked',
                    label: tr(context, 'Marked', 'Marcados'),
                  ),
                ],
                selected: _tab,
                onChanged: (v) => setState(() => _tab = v),
              ),
              const SizedBox(height: 8),
              SectionSwitcher(
                id: _tab,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ix.isEmpty || rows.isEmpty)
                      EmptyState(
                        icon: const Icon(Icons.manage_search),
                        title: tr(context, 'Nothing to list', 'Nada que mostrar'),
                        subtitle: ix.isEmpty
                            ? tr(
                                context,
                                'Messages show up here once you start talking.',
                                'Los mensajes aparecen aquí cuando empecéis a hablar.',
                              )
                            : tr(
                                context,
                                'Nothing in this view yet.',
                                'Aún no hay nada en esta vista.',
                              ),
                      )
                    else
                      ...rows,
                  ],
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }

  Widget _yearHeader(BuildContext context, String y) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
    child: Text(y, style: Theme.of(context).textTheme.titleMedium),
  );

  Future<void> _showEntries(
    String title,
    List<IndexEntry> list,
    Map<String, String> names,
    String locale,
  ) async {
    final day = DateFormat.MMMEd(locale);
    final time = DateFormat.jm(locale);
    final id = await PrismSheet.showFullScreen<String>(
      context: context,
      builder: (ctx, scroll) {
        final rows = <Widget>[];
        String? lastDay;
        for (final e in list) {
          final t = e.message.timestamp.toLocal();
          final d = day.format(t);
          if (d != lastDay) {
            lastDay = d;
            rows.add(
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 2),
                child: Text(d, style: Theme.of(ctx).textTheme.labelLarge),
              ),
            );
          }
          rows.add(
            PrismListRow(
              dense: true,
              title: Text(names[e.message.authorId] ?? '—'),
              subtitle: Text(
                stripCardToken(e.message.content).isEmpty
                    ? tr(ctx, '(attachment)', '(adjunto)')
                    : stripCardToken(e.message.content),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(time.format(t)),
              onTap: () => Navigator.of(ctx).pop(e.message.id),
            ),
          );
        }
        return Column(
          children: [
            PrismSheetTopBar(title: title),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: rows,
              ),
            ),
          ],
        );
      },
    );
    if (id != null && mounted) Navigator.of(context).pop(id);
  }
}

String _mediaLabel(BuildContext c, String t) => switch (t) {
  'image' => tr(c, 'Images', 'Imágenes'),
  'gif' => 'GIFs',
  'voice' => tr(c, 'Voice messages', 'Mensajes de voz'),
  'video' => tr(c, 'Videos', 'Vídeos'),
  'sticker' => 'Stickers',
  _ => tr(c, 'Files', 'Archivos'),
};

IconData _mediaIcon(String t) => switch (t) {
  'image' => Icons.image_outlined,
  'gif' => Icons.gif_box_outlined,
  'voice' => Icons.mic_none,
  'video' => Icons.videocam_outlined,
  _ => Icons.insert_drive_file_outlined,
};

String _cardLabel(String t) =>
    t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
