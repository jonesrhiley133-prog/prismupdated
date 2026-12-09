import 'package:uuid/uuid.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_data.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_cards_view.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/providers/link_providers.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_picker.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const _uuid = Uuid();
String newCardItemId() => _uuid.v4().substring(0, 8);

/// Card types created through the editor (the rest come from other flows).
bool editableCard(CardType t) => switch (t) {
  CardType.share || CardType.capsule || CardType.letter => false,
  CardType.activity || CardType.handover => false,
  _ => true,
};

/// Plain text shown by Prism versions that can't render the card, and used
/// for previews, notifications, search and exports.
String cardFallback(CardType t, Json d, {bool es = false}) {
  String s(String k) => '${d[k] ?? ''}'.trim();
  final title = s('title');
  List<String> list(String k) => [
    for (final e in (d[k] as List?) ?? const [])
      if (e is Map) '${e['text'] ?? ''}' else '$e',
  ];
  return switch (t) {
    CardType.poll =>
      '📊 ${title.isEmpty ? (es ? 'Encuesta' : 'Poll') : title}\n${list('options').map((o) => '• $o').join('\n')}',
    CardType.checklist =>
      '☑️ ${title.isEmpty ? (es ? 'Lista' : 'Checklist') : title}\n${list('items').map((o) => '☐ $o').join('\n')}',
    CardType.decision =>
      '⚖️ ${title.isEmpty ? (es ? 'Decisión' : 'Decision') : title}\n${list('choices').map((o) => '• $o').join('\n')}',
    CardType.event =>
      '📅 $title ${s('start').replaceAll('T', ' ').split('.').first}'.trim(),
    CardType.countdown =>
      '⏳ $title → ${s('target').replaceAll('T', ' ').split('.').first}',
    CardType.mood =>
      '🙂 ${title.isEmpty ? (es ? 'Ánimo' : 'Mood check-in') : title} ${s('prompt')}'
          .trim(),
    CardType.note || CardType.announcement =>
      '${t == CardType.announcement ? '📣 ' : '📝 '}$title\n${s('body')}'
          .trim(),
    CardType.quote => '“${s('text')}”${s('by').isEmpty ? '' : ' — ${s('by')}'}',
    CardType.greeting =>
      '💌 ${title.isEmpty ? '' : '$title\n'}${s('body')}'.trim(),
    CardType.profile => '👤 ${s('snapName')}',
    CardType.compare =>
      '🖼️ ${title.isEmpty ? (es ? 'Antes y después' : 'Before & after') : title}',
    CardType.carousel =>
      '🖼️ ${title.isEmpty ? (es ? 'Galería' : 'Gallery') : title} (${(d['srcs'] as List?)?.length ?? 0})',
    CardType.questionnaire =>
      '❓ $title\n${list('questions').map((o) => '• $o').join('\n')}',
    CardType.contact => '📇 $title ${s('phone')} ${s('email')}'.trim(),
    CardType.memory => '✨ $title\n${s('body')}'.trim(),
    CardType.share => '🔗 ${s('snapTitle')}',
    CardType.capsule =>
      '🔒 ${es ? 'Cápsula del tiempo' : 'Time capsule'}: $title',
    CardType.letter => '✉️ ${es ? 'Carta' : 'Letter'}: $title',
    CardType.activity =>
      '${d['emoji'] ?? '🎲'} $title\n${s('prompt').isEmpty ? s('body') : s('prompt')}'
          .trim(),
    CardType.handover => '🔁 ${es ? 'Relevo' : 'Handover'}: $title',
  };
}

/// Opens the editor for a new card. Returns its data, or null if cancelled.
Future<Json?> composeCard(
  BuildContext context,
  WidgetRef ref,
  CardType type, {
  Json? initial,
}) {
  if (type == CardType.share) return pickSharedRecord(context, ref);
  return PrismSheet.showFullScreen<Json>(
    context: context,
    builder: (ctx, scroll) => _CardEditor(
      type: type,
      initial: initial ?? defaultCardData(type),
      scroll: scroll,
    ),
  );
}

/// Edits an existing card in place (interactions are kept).
Future<void> editCard(
  BuildContext context,
  WidgetRef ref,
  ChatCard card,
) async {
  final type = card.type;
  if (type == null) return;
  final next = await PrismSheet.showFullScreen<Json>(
    context: context,
    builder: (ctx, scroll) => _CardEditor(
      type: type,
      initial: card.data,
      scroll: scroll,
      editing: true,
    ),
  );
  if (next == null) return;
  await ref.read(chatCardActionsProvider).update(card.id, (_) => next);
}

Json defaultCardData(CardType t) => switch (t) {
  CardType.poll => {
    'options': [
      {'id': newCardItemId(), 'text': ''},
      {'id': newCardItemId(), 'text': ''},
    ],
  },
  CardType.checklist => {
    'items': [
      {'id': newCardItemId(), 'text': ''},
    ],
  },
  CardType.decision => {
    'choices': [
      {'id': newCardItemId(), 'text': ''},
      {'id': newCardItemId(), 'text': ''},
    ],
  },
  CardType.greeting => {'style': 'appreciation'},
  CardType.profile => {'kind': 'member'},
  CardType.questionnaire => {
    'questions': [''],
  },
  _ => {},
};

/// Picks any Prism record (habit, note, event, assignment…) to share as a
/// live reference or a snapshot.
Future<Json?> pickSharedRecord(BuildContext context, WidgetRef ref) async {
  final catalog =
      ref.read(recordCatalogProvider).values.where((i) => !i.isPrivate).toList()
        ..sort(
          (a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)),
        );
  final picked = await PrismSheet.showFullScreen<RecordInfo>(
    context: context,
    builder: (ctx, scroll) => _RecordPicker(items: catalog, scroll: scroll),
  );
  if (picked == null || !context.mounted) return null;
  final mode = await mediaChoose<String>(
    context,
    title: tr(context, 'Share as', 'Compartir como'),
    options: [
      (
        'live',
        tr(
          context,
          'Live link (shows current version)',
          'Enlace en vivo (versión actual)',
        ),
        Icons.sync,
      ),
      (
        'snapshot',
        tr(context, 'Snapshot (as it is now)', 'Instantánea (como está ahora)'),
        Icons.photo_camera_outlined,
      ),
    ],
  );
  if (mode == null) return null;
  return {
    'ref': picked.ref.key,
    'module': picked.module,
    'mode': mode,
    'snapTitle': picked.title,
    'snapSubtitle': ?picked.subtitle,
    'snapAt': DateTime.now().toIso8601String(),
  };
}

class _RecordPicker extends StatefulWidget {
  const _RecordPicker({required this.items, required this.scroll});
  final List<RecordInfo> items;
  final ScrollController scroll;
  @override
  State<_RecordPicker> createState() => _RecordPickerState();
}

class _RecordPickerState extends State<_RecordPicker> {
  String _q = '';
  String? _module;
  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final shown = [
      for (final i in widget.items)
        if ((_module == null || i.module == _module) &&
            (q.isEmpty ||
                i.title.toLowerCase().contains(q) ||
                (i.subtitle?.toLowerCase().contains(q) ?? false)))
          i,
    ];
    final modules = {for (final i in widget.items) i.module};
    return Column(
      children: [
        PrismSheetTopBar(
          title: tr(context, 'Share from Prism', 'Compartir de Prism'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PrismTextField(
            hintText: tr(context, 'Search', 'Buscar'),
            prefixIcon: const Icon(Icons.search),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: tr(context, 'All', 'Todo'),
                  selected: _module == null,
                  onTap: () => setState(() => _module = null),
                ),
              ),
              for (final m in recordModules)
                if (modules.contains(m.key))
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: m.label(context),
                      selected: _module == m.key,
                      onTap: () => setState(() => _module = m.key),
                    ),
                  ),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? EmptyState(
                  icon: const Icon(Icons.search_off),
                  title: tr(context, 'Nothing found', 'Nada encontrado'),
                  subtitle: tr(
                    context,
                    'Private records are never offered here.',
                    'Los registros privados nunca aparecen aquí.',
                  ),
                )
              : ListView.builder(
                  controller: widget.scroll,
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final it = shown[i];
                    final m = recordModules
                        .where((x) => x.key == it.module)
                        .firstOrNull;
                    return PrismListRow(
                      leading: Icon(m?.icon ?? Icons.link, color: m?.color),
                      title: Text(
                        it.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          m?.label(context) ?? it.module,
                          if (it.subtitle != null) it.subtitle!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.of(context).pop(it),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

class _CardEditor extends ConsumerStatefulWidget {
  const _CardEditor({
    required this.type,
    required this.initial,
    required this.scroll,
    this.editing = false,
  });
  final CardType type;
  final Json initial;
  final ScrollController scroll;
  final bool editing;
  @override
  ConsumerState<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends ConsumerState<_CardEditor> {
  late Json d = Json.of(widget.initial);
  int _rev = 0; // forces text fields to rebuild after list changes

  void set(String k, Object? v) => setState(() {
    if (v == null) {
      d.remove(k);
    } else {
      d[k] = v;
    }
  });

  List<Json> _items(String k) => [
    for (final e in (d[k] as List?) ?? const [])
      if (e is Map) Json.of(e.cast<String, dynamic>()),
  ];

  List<String> _strs(String k) => [
    for (final e in (d[k] as List?) ?? const []) '$e',
  ];

  bool get _valid => switch (widget.type) {
    CardType.poll =>
      _items('options').where((o) => '${o['text']}'.trim().isNotEmpty).length >=
              2 &&
          '${d['title'] ?? ''}'.trim().isNotEmpty,
    CardType.decision =>
      _items('choices').where((o) => '${o['text']}'.trim().isNotEmpty).length >=
              2 &&
          '${d['title'] ?? ''}'.trim().isNotEmpty,
    CardType.checklist => _items(
      'items',
    ).any((o) => '${o['text']}'.trim().isNotEmpty),
    CardType.event =>
      '${d['title'] ?? ''}'.trim().isNotEmpty && d['start'] != null,
    CardType.countdown => d['target'] != null,
    CardType.quote => '${d['text'] ?? ''}'.trim().isNotEmpty,
    CardType.note ||
    CardType.announcement ||
    CardType.greeting => '${d['body'] ?? ''}'.trim().isNotEmpty,
    CardType.profile => d['ref'] != null,
    CardType.compare => d['before'] != null && d['after'] != null,
    CardType.carousel => (d['srcs'] as List?)?.isNotEmpty ?? false,
    CardType.questionnaire => _strs(
      'questions',
    ).any((q) => q.trim().isNotEmpty),
    CardType.contact => '${d['title'] ?? ''}'.trim().isNotEmpty,
    CardType.memory => '${d['title'] ?? ''}'.trim().isNotEmpty,
    _ => true,
  };

  Json _clean() {
    final out = Json.of(d);
    for (final k in ['options', 'choices', 'items']) {
      if (out[k] is List) {
        out[k] = [
          for (final e in _items(k))
            if ('${e['text']}'.trim().isNotEmpty) e,
        ];
      }
    }
    if (out['questions'] is List)
      out['questions'] = [
        for (final q in _strs('questions'))
          if (q.trim().isNotEmpty) q.trim(),
      ];
    return out;
  }

  Widget _text(String k, String label, {int maxLines = 1, String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PrismTextField(
          key: ValueKey('$k$_rev'),
          initialValue: '${d[k] ?? ''}',
          labelText: label,
          hintText: hint,
          maxLines: maxLines,
          onChanged: (v) => set(k, v.isEmpty ? null : v),
        ),
      );

  Future<DateTime?> _pickDateTime(DateTime? initial, {bool time = true}) async {
    final now = DateTime.now();
    final day = await showPrismDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
    );
    if (day == null || !time || !mounted) return day;
    final t = await showPrismTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? now),
    );
    if (t == null) return DateTime(day.year, day.month, day.day, 9);
    return DateTime(day.year, day.month, day.day, t.hour, t.minute);
  }

  Widget _dateRow(
    String k,
    String label, {
    bool time = true,
    bool clearable = true,
  }) {
    final v = DateTime.tryParse('${d[k] ?? ''}');
    String two(int n) => n.toString().padLeft(2, '0');
    return PrismListRow(
      leading: const Icon(Icons.event),
      title: Text(label),
      subtitle: Text(
        v == null
            ? tr(context, 'Not set', 'Sin fijar')
            : '${v.year}-${two(v.month)}-${two(v.day)}${time ? ' ${two(v.hour)}:${two(v.minute)}' : ''}',
      ),
      trailing: v != null && clearable
          ? PrismIconButton(
              icon: Icons.close,
              tooltip: tr(context, 'Clear', 'Quitar'),
              onPressed: () => set(k, null),
            )
          : null,
      onTap: () async {
        final p = await _pickDateTime(v, time: time);
        if (p != null) set(k, p.toIso8601String());
      },
    );
  }

  /// Editable list of `{id, text, …}` maps.
  Widget _itemList(
    String k,
    String label, {
    bool checklist = false,
    bool proCon = false,
  }) {
    final items = _items(k);
    final members = ref.watch(allMembersProvider).value ?? const <Member>[];
    void save(List<Json> next) => set(k, next);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        for (var i = 0; i < items.length; i++)
          Padding(
            key: ValueKey('${items[i]['id']}'),
            padding: EdgeInsets.only(
              bottom: 8,
              left: checklist
                  ? 20.0 * ((items[i]['depth'] as num?)?.toInt() ?? 0)
                  : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: PrismTextField(
                        key: ValueKey('${items[i]['id']}$_rev'),
                        initialValue: '${items[i]['text'] ?? ''}',
                        hintText: '${tr(context, 'Item', 'Elemento')} ${i + 1}',
                        onChanged: (v) {
                          items[i]['text'] = v;
                          d[k] = items;
                          setState(() {});
                        },
                      ),
                    ),
                    PrismPopupMenu<String>(
                      icon: Icons.more_vert,
                      items: [
                        if (i > 0)
                          PrismMenuItem(
                            value: 'up',
                            label: tr(context, 'Move up', 'Subir'),
                            icon: Icons.arrow_upward,
                          ),
                        if (i < items.length - 1)
                          PrismMenuItem(
                            value: 'down',
                            label: tr(context, 'Move down', 'Bajar'),
                            icon: Icons.arrow_downward,
                          ),
                        if (checklist) ...[
                          PrismMenuItem(
                            value: 'in',
                            label: tr(
                              context,
                              'Indent (sub-item)',
                              'Sangrar (subelemento)',
                            ),
                            icon: Icons.format_indent_increase,
                          ),
                          PrismMenuItem(
                            value: 'out',
                            label: tr(context, 'Outdent', 'Quitar sangría'),
                            icon: Icons.format_indent_decrease,
                          ),
                          PrismMenuItem(
                            value: 'assign',
                            label: tr(context, 'Assign', 'Asignar'),
                            icon: Icons.person_add_alt,
                          ),
                          PrismMenuItem(
                            value: 'due',
                            label: tr(context, 'Due date', 'Fecha límite'),
                            icon: Icons.event,
                          ),
                          PrismMenuItem(
                            value: 'note',
                            label: tr(context, 'Note', 'Nota'),
                            icon: Icons.notes,
                          ),
                        ],
                        if (proCon) ...[
                          PrismMenuItem(
                            value: 'pro',
                            label: tr(context, 'Add pro', 'Añadir ventaja'),
                            icon: Icons.add,
                          ),
                          PrismMenuItem(
                            value: 'con',
                            label: tr(context, 'Add con', 'Añadir desventaja'),
                            icon: Icons.remove,
                          ),
                        ],
                        PrismMenuItem(
                          value: 'del',
                          label: tr(context, 'Remove', 'Quitar'),
                          icon: Icons.delete_outline,
                          destructive: true,
                        ),
                      ],
                      onSelected: (v) async {
                        switch (v) {
                          case 'up':
                            if (checklist) {
                              save(
                                ChecklistCard.items(
                                  ChecklistCard.moveBlock(
                                    {'items': items},
                                    i,
                                    up: true,
                                  ),
                                ),
                              );
                            } else {
                              items.insert(i - 1, items.removeAt(i));
                              save(items);
                            }
                            _rev++;
                          case 'down':
                            if (checklist) {
                              save(
                                ChecklistCard.items(
                                  ChecklistCard.moveBlock(
                                    {'items': items},
                                    i,
                                    up: false,
                                  ),
                                ),
                              );
                            } else {
                              items.insert(i + 1, items.removeAt(i));
                              save(items);
                            }
                            _rev++;
                          case 'in':
                            items[i]['depth'] =
                                (((items[i]['depth'] as num?)?.toInt() ?? 0) +
                                        1)
                                    .clamp(0, 3);
                            save(items);
                          case 'out':
                            items[i]['depth'] =
                                (((items[i]['depth'] as num?)?.toInt() ?? 0) -
                                        1)
                                    .clamp(0, 3);
                            save(items);
                          case 'assign':
                            final m = await mediaChoose<String>(
                              context,
                              title: tr(context, 'Assign to', 'Asignar a'),
                              selected: items[i]['assignee'] as String? ?? '',
                              options: [
                                (
                                  '',
                                  tr(context, 'Nobody', 'Nadie'),
                                  Icons.block,
                                ),
                                for (final m in members.where(
                                  (m) => !m.isDeleted,
                                ))
                                  (m.id, m.name, null),
                              ],
                            );
                            if (m == null) return;
                            if (m.isEmpty) {
                              items[i].remove('assignee');
                            } else {
                              items[i]['assignee'] = m;
                            }
                            save(items);
                          case 'due':
                            final p = await _pickDateTime(
                              DateTime.tryParse('${items[i]['due'] ?? ''}'),
                              time: false,
                            );
                            if (p != null) {
                              items[i]['due'] = p.toIso8601String();
                              save(items);
                            }
                          case 'note':
                            if (!context.mounted) return;
                            final n = await mediaAskText(
                              context,
                              title: tr(context, 'Item note', 'Nota'),
                              initial: '${items[i]['note'] ?? ''}',
                              maxLines: 3,
                            );
                            if (n == null) return;
                            if (n.trim().isEmpty) {
                              items[i].remove('note');
                            } else {
                              items[i]['note'] = n.trim();
                            }
                            save(items);
                          case 'pro' || 'con':
                            if (!context.mounted) return;
                            final t = await mediaAskText(
                              context,
                              title: v == 'pro'
                                  ? tr(context, 'Pro', 'Ventaja')
                                  : tr(context, 'Con', 'Desventaja'),
                            );
                            if (t == null || t.trim().isEmpty) return;
                            final key = v == 'pro' ? 'pros' : 'cons';
                            items[i][key] = [
                              ...((items[i][key] as List?) ?? const []),
                              t.trim(),
                            ];
                            save(items);
                          case 'del':
                            items.removeAt(i);
                            save(items);
                            _rev++;
                        }
                      },
                    ),
                  ],
                ),
                if (checklist || proCon)
                  Builder(
                    builder: (_) {
                      final it = items[i];
                      final bits = [
                        if (it['assignee'] != null)
                          '→ ${members.where((m) => m.id == it['assignee']).map((m) => m.name).firstOrNull ?? '—'}',
                        if (DateTime.tryParse('${it['due'] ?? ''}')
                            case final due?)
                          '${tr(context, 'due', 'vence')} ${due.toIso8601String().substring(0, 10)}',
                        if (it['note'] != null) '${it['note']}',
                        for (final p in (it['pros'] as List?) ?? const [])
                          '＋ $p',
                        for (final c in (it['cons'] as List?) ?? const [])
                          '－ $c',
                      ];
                      return bits.isEmpty
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(top: 2, left: 4),
                              child: Text(
                                bits.join(' · '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            );
                    },
                  ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add', 'Añadir'),
            icon: Icons.add,
            density: PrismControlDensity.compact,
            tone: PrismButtonTone.subtle,
            onPressed: () => save([
              ...items,
              {'id': newCardItemId(), 'text': ''},
            ]),
          ),
        ),
      ],
    );
  }

  Widget _strList(String k, String label) {
    final qs = _strs(k);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        for (var i = 0; i < qs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    key: ValueKey('$k$i$_rev'),
                    initialValue: qs[i],
                    hintText: '${i + 1}',
                    onChanged: (v) {
                      qs[i] = v;
                      d[k] = qs;
                      setState(() {});
                    },
                  ),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  tooltip: tr(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(() {
                    qs.removeAt(i);
                    d[k] = qs;
                    _rev++;
                  }),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: tr(context, 'Add question', 'Añadir pregunta'),
            icon: Icons.add,
            density: PrismControlDensity.compact,
            tone: PrismButtonTone.subtle,
            onPressed: () => set(k, [...qs, '']),
          ),
        ),
      ],
    );
  }

  Widget _imagePick(String k, String label) {
    final src = d[k] as String?;
    final entry = src == null ? null : ref.watch(mediaBySrcProvider)[src];
    return PrismListRow(
      leading: entry == null
          ? const Icon(Icons.image_outlined)
          : MediaThumb(entry: entry, size: 44, showType: false),
      title: Text(label),
      subtitle: Text(
        src == null
            ? tr(context, 'Choose from your library', 'Elige de tu biblioteca')
            : tr(context, 'Chosen', 'Elegida'),
      ),
      showChevron: true,
      onTap: () async {
        final p = await showMediaPicker(
          context,
          ref,
          title: label,
          groups: {MediaGroup.images},
        );
        if (p != null && p.isNotEmpty) set(k, p.first);
      },
    );
  }

  List<Widget> _fields() {
    final members = (ref.watch(allMembersProvider).value ?? const <Member>[])
        .where((m) => !m.isDeleted)
        .toList();
    switch (widget.type) {
      case CardType.poll:
        return [
          _text('title', tr(context, 'Question', 'Pregunta')),
          _itemList('options', tr(context, 'Options', 'Opciones')),
          PrismSwitchRow(
            title: tr(
              context,
              'Allow several choices',
              'Permitir varias opciones',
            ),
            value: d['multi'] == true,
            onChanged: (v) => set('multi', v),
          ),
          PrismSwitchRow(
            title: tr(
              context,
              'Hide who voted for what',
              'Ocultar quién votó qué',
            ),
            value: d['anonymous'] == true,
            onChanged: (v) => set('anonymous', v),
          ),
          _dateRow('deadline', tr(context, 'Closes', 'Cierra')),
        ];
      case CardType.checklist:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _text('desc', tr(context, 'Description', 'Descripción'), maxLines: 3),
          _itemList(
            'items',
            tr(context, 'Items', 'Elementos'),
            checklist: true,
          ),
        ];
      case CardType.decision:
        return [
          _text(
            'title',
            tr(context, 'What needs deciding?', '¿Qué hay que decidir?'),
          ),
          _text('desc', tr(context, 'Details', 'Detalles'), maxLines: 3),
          _itemList(
            'choices',
            tr(context, 'Choices', 'Opciones'),
            proCon: true,
          ),
          _dateRow('deadline', tr(context, 'Decide by', 'Decidir antes de')),
        ];
      case CardType.event:
        return [
          _text('title', tr(context, 'Event', 'Evento')),
          PrismSwitchRow(
            title: tr(context, 'All day', 'Todo el día'),
            value: d['allDay'] == true,
            onChanged: (v) => set('allDay', v),
          ),
          _dateRow(
            'start',
            tr(context, 'Starts', 'Empieza'),
            time: d['allDay'] != true,
            clearable: false,
          ),
          if (d['allDay'] != true)
            _dateRow('end', tr(context, 'Ends', 'Termina')),
          _text('place', tr(context, 'Place', 'Lugar')),
          _text('desc', tr(context, 'Details', 'Detalles'), maxLines: 4),
        ];
      case CardType.countdown:
        return [
          _text('title', tr(context, 'Counting down to', 'Cuenta atrás para')),
          _dateRow('target', tr(context, 'When', 'Cuándo'), clearable: false),
        ];
      case CardType.mood:
        return [
          _text(
            'title',
            tr(context, 'Title', 'Título'),
            hint: tr(context, 'Mood check-in', 'Ánimo'),
          ),
          _text(
            'prompt',
            tr(context, 'Question', 'Pregunta'),
            hint: tr(
              context,
              'How is everyone feeling?',
              '¿Cómo se siente cada quien?',
            ),
          ),
        ];
      case CardType.note:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _text('body', tr(context, 'Text', 'Texto'), maxLines: 10),
          PrismSwitchRow(
            title: tr(context, 'Start collapsed', 'Empezar plegada'),
            value: d['collapsed'] == true,
            onChanged: (v) => set('collapsed', v),
          ),
        ];
      case CardType.announcement:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _text('body', tr(context, 'Announcement', 'Anuncio'), maxLines: 8),
          PrismSwitchRow(
            title: tr(context, 'Mark as important', 'Marcar como importante'),
            value: d['important'] == true,
            onChanged: (v) => set('important', v),
          ),
        ];
      case CardType.quote:
        return [
          _text('text', tr(context, 'Quote', 'Cita'), maxLines: 5),
          _text('by', tr(context, 'Said by', 'Dicho por')),
        ];
      case CardType.greeting:
        return [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in greetingStyles)
                PrismChip(
                  label: '${s.$2} ${tr(context, s.$3, s.$4)}',
                  selected: d['style'] == s.$1,
                  onTap: () => set('style', s.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PrismSelect<String>(
            labelText: tr(context, 'To', 'Para'),
            value: d['to'] as String? ?? '',
            items: [
              PrismSelectItem(
                value: '',
                label: tr(context, 'Everyone', 'Todos'),
              ),
              for (final m in members)
                PrismSelectItem(value: m.id, label: m.name),
            ],
            onChanged: (v) => set('to', v == null || v.isEmpty ? null : v),
          ),
          const SizedBox(height: 12),
          _text('title', tr(context, 'Title (optional)', 'Título (opcional)')),
          _text('body', tr(context, 'Message', 'Mensaje'), maxLines: 6),
          _text('emoji', tr(context, 'Emoji (optional)', 'Emoji (opcional)')),
          if (d['style'] == 'gift')
            _text(
              'gift',
              tr(context, 'Gift emoji', 'Emoji del regalo'),
              hint: '🌷 🧸 🍪',
            ),
        ];
      case CardType.profile:
        final groups =
            ref.watch(allGroupsProvider).value ?? const <MemberGroup>[];
        final subsystems = [
          for (final i in ref.watch(recordCatalogProvider).values)
            if (i.module == 'subsystem') i,
        ];
        final kind = '${d['kind'] ?? 'member'}';
        return [
          PrismSegmentedControl<String>(
            segments: [
              PrismSegment(
                value: 'member',
                label: tr(context, 'Alter', 'Alter'),
              ),
              PrismSegment(
                value: 'group',
                label: tr(context, 'Group', 'Grupo'),
              ),
              PrismSegment(
                value: 'subsystem',
                label: tr(context, 'Subsystem', 'Subsistema'),
              ),
            ],
            selected: kind,
            onChanged: (v) => setState(() {
              d['kind'] = v;
              d.remove('ref');
              d.remove('snapName');
            }),
          ),
          const SizedBox(height: 12),
          PrismSelect<String>(
            labelText: tr(context, 'Profile', 'Perfil'),
            value: d['ref'] as String?,
            items: [
              if (kind == 'member')
                for (final m in members)
                  PrismSelectItem(value: m.id, label: m.name),
              if (kind == 'group')
                for (final g in groups)
                  PrismSelectItem(
                    value: g.id,
                    label: '${g.emoji ?? ''} ${g.name}'.trim(),
                  ),
              if (kind == 'subsystem')
                for (final s in subsystems)
                  PrismSelectItem(value: s.ref.id, label: s.title),
            ],
            onChanged: (v) {
              if (v == null) return;
              final name = switch (kind) {
                'group' =>
                  groups.where((g) => g.id == v).map((g) => g.name).firstOrNull,
                'subsystem' =>
                  subsystems
                      .where((s) => s.ref.id == v)
                      .map((s) => s.title)
                      .firstOrNull,
                _ =>
                  members
                      .where((m) => m.id == v)
                      .map((m) => m.name)
                      .firstOrNull,
              };
              setState(() {
                d['ref'] = v;
                d['snapName'] = name ?? '';
              });
            },
          ),
          const SizedBox(height: 12),
          _text('note', tr(context, 'Note (optional)', 'Nota (opcional)')),
        ];
      case CardType.compare:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _imagePick('before', tr(context, 'Before', 'Antes')),
          _imagePick('after', tr(context, 'After', 'Después')),
          _text('caption', tr(context, 'Caption', 'Pie de foto')),
        ];
      case CardType.carousel:
        final srcs = [for (final s in (d['srcs'] as List?) ?? const []) '$s'];
        return [
          _text('title', tr(context, 'Title', 'Título')),
          PrismListRow(
            leading: const Icon(Icons.collections_outlined),
            title: Text(tr(context, 'Images', 'Imágenes')),
            subtitle: Text(
              '${srcs.length} ${tr(context, 'chosen', 'elegidas')}',
            ),
            showChevron: true,
            onTap: () async {
              final p = await showMediaPicker(
                context,
                ref,
                multiple: true,
                groups: {MediaGroup.images},
              );
              if (p != null && p.isNotEmpty)
                set('srcs', [...srcs, ...p.where((x) => !srcs.contains(x))]);
            },
          ),
          if (srcs.isNotEmpty)
            PrismButton(
              label: tr(context, 'Clear images', 'Quitar imágenes'),
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              onPressed: () => set('srcs', null),
            ),
          _text('caption', tr(context, 'Caption', 'Pie de foto')),
        ];
      case CardType.questionnaire:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _strList('questions', tr(context, 'Questions', 'Preguntas')),
        ];
      case CardType.contact:
        return [
          _text('title', tr(context, 'Name', 'Nombre')),
          _text('phone', tr(context, 'Phone', 'Teléfono')),
          _text('email', tr(context, 'Email', 'Correo')),
          _text('web', tr(context, 'Website', 'Sitio web')),
          _text('note', tr(context, 'Note', 'Nota'), maxLines: 3),
        ];
      case CardType.memory:
        return [
          _text('title', tr(context, 'Title', 'Título')),
          _dateRow('date', tr(context, 'Date', 'Fecha'), time: false),
          _imagePick('img', tr(context, 'Photo', 'Foto')),
          _text('body', tr(context, 'What happened', 'Qué pasó'), maxLines: 6),
        ];
      default:
        return [_text('title', tr(context, 'Title', 'Título'))];
    }
  }

  @override
  Widget build(BuildContext context) {
    return TrackerEditorScaffold(
      title: widget.editing
          ? '${tr(context, 'Edit', 'Editar')} · ${cardTypeLabel(context, widget.type)}'
          : cardTypeLabel(context, widget.type),
      canSave: _valid,
      scrollController: widget.scroll,
      onSave: () => Navigator.of(context).pop(_clean()),
      children: _fields(),
    );
  }
}
