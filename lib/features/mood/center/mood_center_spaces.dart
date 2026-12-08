import 'dart:async';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/experiences/color_sheet.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_history.dart';
import 'package:prism_plurality/features/mood/center/mood_center_insights.dart';
import 'package:prism_plurality/features/mood/center/mood_center_state.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/data/emotion_library.dart';
import 'package:prism_plurality/features/mood/providers/emotion_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_emoji_picker.dart';

// ── Headmates ────────────────────────────────────────────────────────────────

class MoodHeadmatesPage extends ConsumerWidget {
  const MoodHeadmatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(moodVisibleEntriesProvider);
    final meta = ref.watch(moodMetaProvider);
    final members =
        ref.watch(activeMemberListProvider).value ?? const <Member>[];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final per = perMember(entries, meta);
    final last = <String?, DateTime>{};
    for (final e in entries) {
      for (final m in entryMembers(e, meta[e.id])) {
        last[m] ??= e.recordedAt;
      }
    }
    final ordered = [...members]
      ..sort((a, b) => (per[b.id]?.$1 ?? 0).compareTo(per[a.id]?.$1 ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Each headmate has their own history, patterns and moods. A change in mood is never treated as a switch.',
            'Cada headmate tiene su historial, patrones y ánimos. Un cambio de ánimo nunca se trata como un cambio de frente.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        if (per[null] case (final n, final top))
          _HeadmateCard(
            id: null,
            name: tr(
              context,
              'Collective & unattributed',
              'Colectivo y sin atribuir',
            ),
            count: n,
            top: top,
            last: last[null],
          ),
        for (final m in ordered)
          _HeadmateCard(
            id: m.id,
            name: m.effectiveName(preferDisplayName: prefer),
            count: per[m.id]?.$1 ?? 0,
            top: per[m.id]?.$2 ?? const [],
            last: last[m.id],
          ),
      ],
    );
  }
}

class _HeadmateCard extends StatelessWidget {
  const _HeadmateCard({
    required this.id,
    required this.name,
    required this.count,
    required this.top,
    required this.last,
  });
  final String? id;
  final String name;
  final int count;
  final List<String> top;
  final DateTime? last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: const EdgeInsets.all(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MoodHeadmateScreen(memberId: id, name: name),
          ),
        ),
        child: Row(
          children: [
            MoodHeadmateAvatar(id, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    count == 0
                        ? (es ? 'Sin registros todavía' : 'No check-ins yet')
                        : [
                            es ? '$count registros' : '$count check-ins',
                            if (last != null)
                              DateFormat('d MMM').format(last!.toLocal()),
                          ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            for (final k in top)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: MoodGlyph(k, size: 24),
              ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

enum _HeadmateTab { patterns, history, library, prefs }

/// One headmate's mood space: check in as them, their patterns, history,
/// personal mood library and check-in preferences.
class MoodHeadmateScreen extends ConsumerStatefulWidget {
  const MoodHeadmateScreen({
    super.key,
    required this.memberId,
    required this.name,
  });
  final String? memberId;
  final String name;

  @override
  ConsumerState<MoodHeadmateScreen> createState() => _MoodHeadmateScreenState();
}

class _MoodHeadmateScreenState extends ConsumerState<MoodHeadmateScreen> {
  _HeadmateTab _tab = _HeadmateTab.patterns;

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    final id = widget.memberId;
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: widget.name,
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: AppIcons.add,
            tooltip: tr(context, 'Check in', 'Registrar'),
            onPressed: () => showMoodCheckIn(context, memberId: id),
          ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
          children: [
            Center(child: MoodHeadmateAvatar(id, size: 72)),
            const SizedBox(height: 14),
            if (id == null)
              _HistoryForCollective()
            else ...[
              PrismSegmentedControl<_HeadmateTab>(
                segments: [
                  PrismSegment(
                    value: _HeadmateTab.patterns,
                    label: es ? 'Patrones' : 'Patterns',
                  ),
                  PrismSegment(
                    value: _HeadmateTab.history,
                    label: es ? 'Historial' : 'History',
                  ),
                  PrismSegment(
                    value: _HeadmateTab.library,
                    label: es ? 'Ánimos' : 'Moods',
                  ),
                  PrismSegment(
                    value: _HeadmateTab.prefs,
                    label: es ? 'Ajustes' : 'Prefs',
                  ),
                ],
                selected: _tab,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 14),
              switch (_tab) {
                _HeadmateTab.patterns => MoodInsightsPage(memberId: id),
                _HeadmateTab.history => MoodHistoryPage(memberId: id),
                _HeadmateTab.library => _PersonalLibrary(memberId: id),
                _HeadmateTab.prefs => MemberMoodPrefs(memberId: id),
              },
            ],
          ],
        ),
      ),
    );
  }
}

class _HistoryForCollective extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = ref.watch(moodMetaProvider);
    final list = [
      for (final e in ref.watch(moodVisibleEntriesProvider))
        if ((meta[e.id]?.attribution ??
                (e.memberId == null
                    ? MoodAttribution.unattributed
                    : MoodAttribution.individual)) !=
            MoodAttribution.individual)
          e,
    ];
    if (list.isEmpty) {
      return EmptyState(
        icon: const Icon(Icons.groups_2_outlined),
        title: tr(context, 'Nothing here yet', 'Nada todavía'),
        subtitle: tr(
          context,
          'Collective and unattributed check-ins appear here.',
          'Aquí aparecen los registros colectivos y sin atribuir.',
        ),
      );
    }
    return Column(
      children: [
        for (final e in list)
          MoodEntryCard(
            entry: e,
            showDate: true,
            onTap: () => showMoodCheckIn(context, editing: e),
          ),
      ],
    );
  }
}

class _PersonalLibrary extends ConsumerWidget {
  const _PersonalLibrary({required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final mine = ref
        .watch(customMoodsProvider)
        .where((m) => m.memberId == memberId)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Moods only this headmate sees in their check-ins.',
            'Ánimos que solo ve este headmate en sus registros.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final m in mine) _CustomMoodRow(m),
        const SizedBox(height: 8),
        PrismButton(
          label: tr(
            context,
            'New mood for this headmate',
            'Nuevo ánimo para este headmate',
          ),
          icon: Icons.add,
          onPressed: () => editCustomMood(context, ref, memberId: memberId),
        ),
      ],
    );
  }
}

/// Per-headmate check-in overrides: mode and display.
class MemberMoodPrefs extends ConsumerWidget {
  const MemberMoodPrefs({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = moodEs(context);
    final s = ref.watch(moodSettingsProvider);
    final own = s.memberPrefs(memberId);
    Future<void> set(String k, Object? v) {
      final all = {
        ...?(s.f['members'] as Map?)?.map((k, v) => MapEntry('$k', v)),
      };
      final mine = {...own, k: v}..removeWhere((_, v) => v == null);
      all[memberId] = mine;
      return ref.read(moodCenterActionsProvider).saveSettings({'members': all});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Used when this headmate checks in. Leave on “Same as everyone” to follow the main settings.',
            'Se usa cuando este headmate registra. Deja «Igual que todos» para seguir los ajustes generales.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        PrismSelect<String?>(
          labelText: tr(context, 'Check-in mode', 'Modo de registro'),
          value: own['mode'] as String?,
          items: [
            PrismSelectItem(
              value: null,
              label: es ? 'Igual que todos' : 'Same as everyone',
            ),
            for (final m in LogMode.values)
              PrismSelectItem(value: m.name, label: es ? m.es : m.en),
          ],
          onChanged: (v) => set('mode', v),
        ),
        const SizedBox(height: 10),
        PrismSelect<String?>(
          labelText: tr(context, 'Show moods as', 'Mostrar ánimos como'),
          value: own['display'] as String?,
          items: [
            PrismSelectItem(
              value: null,
              label: es ? 'Igual que todos' : 'Same as everyone',
            ),
            for (final d in MoodDisplay.values)
              PrismSelectItem(value: d.name, label: moodDisplayLabel(d, es)),
          ],
          onChanged: (v) => set('display', v),
        ),
        const SizedBox(height: 10),
        PrismSelect<String?>(
          labelText: tr(context, 'Scales', 'Escalas'),
          value: own['scaleStyle'] as String?,
          items: [
            PrismSelectItem(
              value: null,
              label: es ? 'Igual que todos' : 'Same as everyone',
            ),
            for (final d in ScaleStyle.values)
              PrismSelectItem(value: d.name, label: scaleStyleLabel(d, es)),
          ],
          onChanged: (v) => set('scaleStyle', v),
        ),
      ],
    );
  }
}

String moodDisplayLabel(MoodDisplay d, bool es) => switch (d) {
  MoodDisplay.emoji => 'Emoji',
  MoodDisplay.face => es ? 'Cara ilustrada' : 'Illustrated face',
  MoodDisplay.icon => es ? 'Icono' : 'Icon',
  MoodDisplay.text => es ? 'Solo texto' : 'Text only',
};

String scaleStyleLabel(ScaleStyle s, bool es) => switch (s) {
  ScaleStyle.numbers => es ? 'Números 1–10' : 'Numbers 1–10',
  ScaleStyle.words => es ? 'Palabras' : 'Words',
  ScaleStyle.dots => es ? 'Puntos' : 'Dots',
};

// ── Mood Library ─────────────────────────────────────────────────────────────

enum _LibTab { moods, influences, questions }

class MoodLibraryPage extends ConsumerStatefulWidget {
  const MoodLibraryPage({super.key});

  @override
  ConsumerState<MoodLibraryPage> createState() => _MoodLibraryPageState();
}

class _MoodLibraryPageState extends ConsumerState<MoodLibraryPage> {
  _LibTab _tab = _LibTab.moods;

  @override
  Widget build(BuildContext context) {
    final es = moodEs(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<_LibTab>(
          segments: [
            PrismSegment(value: _LibTab.moods, label: es ? 'Ánimos' : 'Moods'),
            PrismSegment(
              value: _LibTab.influences,
              label: es ? 'Influencias' : 'Influences',
            ),
            PrismSegment(
              value: _LibTab.questions,
              label: es ? 'Preguntas' : 'Questions',
            ),
          ],
          selected: _tab,
          onChanged: (t) => setState(() => _tab = t),
        ),
        const SizedBox(height: 14),
        switch (_tab) {
          _LibTab.moods => const _MoodsLibrary(),
          _LibTab.influences => const _InfluenceLibrary(),
          _LibTab.questions => const _QuestionLibrary(),
        },
      ],
    );
  }
}

class _MoodsLibrary extends ConsumerWidget {
  const _MoodsLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final custom = ref.watch(customMoodsProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final favs = (ref.watch(favoriteEmotionsProvider).value ?? const <String>[])
        .toSet();
    final shared = custom.where((m) => m.memberId == null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          es
              ? 'Toca un ánimo para marcarlo como favorito. Toca el nombre de un grupo para renombrarlo o cambiar su color. ${allBuiltInEmotions.length} emociones en total más las tuyas.'
              : 'Tap a mood to star it as a favourite. Tap a group’s name to rename or recolour it. ${allBuiltInEmotions.length} emotions in all, plus your own.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        MoodCard(
          title: tr(context, 'Your moods', 'Tus ánimos'),
          trailing: PrismButton(
            label: tr(context, 'New', 'Nuevo'),
            icon: Icons.add,
            density: PrismControlDensity.compact,
            onPressed: () => editCustomMood(context, ref),
          ),
          child: shared.isEmpty
              ? Text(
                  tr(
                    context,
                    'Make moods with your own name, emoji, colour and meaning.',
                    'Crea ánimos con tu nombre, emoji, color y significado.',
                  ),
                  style: theme.textTheme.bodySmall,
                )
              : Column(children: [for (final m in shared) _CustomMoodRow(m)]),
        ),
        for (final g in moodGroups)
          MoodCard(
            onTap: () => _editGroup(context, ref, g),
            title: '${g.emoji}  ${settings.groupLabel(g, es)}',
            trailing: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: settings.groupColor(g),
                shape: BoxShape.circle,
              ),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in [
                  ...g.keys,
                  for (final c in custom)
                    if (moodGroupOf(c.key, customGroups: groups).key == g.key)
                      c.key,
                ])
                  PrismChip(
                    avatar: favs.contains(k)
                        ? const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: Color(0xFFF2B33D),
                          )
                        : MoodGlyph(k, size: 18),
                    label: emotionLabel(k),
                    selected: favs.contains(k),
                    selectedColor: settings.groupColor(g),
                    onTap: () => ref
                        .read(emotionPrefsNotifierProvider.notifier)
                        .toggleFavorite(k),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _editGroup(
    BuildContext context,
    WidgetRef ref,
    MoodGroup g,
  ) async {
    final es = moodEs(context);
    final s = ref.read(moodSettingsProvider);
    final name = await mediaAskTextLocal(
      context,
      title: tr(context, 'Rename group', 'Renombrar grupo'),
      initial: s.groupLabel(g, es),
    );
    if (!context.mounted) return;
    final color = await showPrismColorPicker(
      context: context,
      initial: s.groupColor(g),
      title: tr(context, 'Group colour', 'Color del grupo'),
    );
    final names = {
      ...?(s.f['groupNames'] as Map?)?.map((k, v) => MapEntry('$k', v)),
    };
    final colors = {...s.groupColors};
    if (name != null) {
      if (name.trim().isEmpty || name.trim() == g.label(es)) {
        names.remove(g.key);
      } else {
        names[g.key] = name.trim();
      }
    }
    if (color != null) colors[g.key] = color.toARGB32();
    await ref.read(moodCenterActionsProvider).saveSettings({
      'groupNames': names,
      'groupColors': colors,
    });
  }
}

/// A one-line text prompt (kept local so this file has no media import).
Future<String?> mediaAskTextLocal(
  BuildContext context, {
  required String title,
  String initial = '',
}) {
  final c = TextEditingController(text: initial);
  return PrismDialog.show<String>(
    context: context,
    title: title,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(controller: c, autofocus: true),
        const SizedBox(height: 16),
        PrismButton(
          label: tr(ctx, 'Save', 'Guardar'),
          tone: PrismButtonTone.filled,
          onPressed: () => Navigator.of(ctx).pop(c.text),
        ),
      ],
    ),
  );
}

class _CustomMoodRow extends ConsumerWidget {
  const _CustomMoodRow(this.m);
  final CustomMood m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = moodEs(context);
    final g = m.group == null ? null : moodGroupByKey(m.group);
    return PrismListRow(
      padding: const EdgeInsets.symmetric(vertical: 6),
      leading: MoodGlyph(m.key, size: 30),
      title: Text(m.label),
      subtitle: Text(
        [
          if (g != null) ref.watch(moodSettingsProvider).groupLabel(g, es),
          if (m.description?.isNotEmpty ?? false) m.description!,
          if (m.record == null)
            (es ? 'Emoción personalizada anterior' : 'Earlier custom emotion'),
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      showChevron: m.record != null,
      onTap: () => editCustomMood(context, ref, existing: m),
    );
  }
}

/// Create or edit a custom mood: name, emoji, colour, description, group
/// and whose library it belongs to.
Future<void> editCustomMood(
  BuildContext context,
  WidgetRef ref, {
  CustomMood? existing,
  String? memberId,
}) async {
  final name = TextEditingController(text: existing?.label ?? '');
  final desc = TextEditingController(text: existing?.description ?? '');
  var emoji = existing?.emoji;
  var color = existing?.color;
  var group = existing?.group ?? 'mixed';
  var owner = existing?.memberId ?? memberId;
  await PrismSheet.show<void>(
    context: context,
    title: existing == null
        ? tr(context, 'New mood', 'Nuevo ánimo')
        : tr(context, 'Edit mood', 'Editar ánimo'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final es = moodEs(ctx);
        final members =
            ref.read(activeMemberListProvider).value ?? const <Member>[];
        final prefer = ref.read(memberNamePreferDisplayProvider);
        final settings = ref.read(moodSettingsProvider);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkResponse(
                    onTap: () async {
                      final e = await PrismEmojiPicker.showPicker(ctx);
                      if (e != null) set(() => emoji = e);
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Color(
                          color ?? moodGroupByKey(group)!.color.toARGB32(),
                        ).withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        emoji ?? moodGroupByKey(group)!.emoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrismTextField(
                      controller: name,
                      labelText: tr(ctx, 'Name', 'Nombre'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PrismTextField(
                controller: desc,
                labelText: tr(
                  ctx,
                  'What it means to you',
                  'Qué significa para ti',
                ),
                minLines: 1,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              PrismSelect<String>(
                labelText: tr(ctx, 'Group', 'Grupo'),
                value: group,
                items: [
                  for (final g in moodGroups)
                    PrismSelectItem(
                      value: g.key,
                      label: '${g.emoji} ${settings.groupLabel(g, es)}',
                    ),
                ],
                onChanged: (v) => set(() => group = v ?? group),
              ),
              const SizedBox(height: 12),
              PrismSelect<String?>(
                labelText: tr(ctx, 'Whose mood is it?', '¿De quién es?'),
                value: owner,
                items: [
                  PrismSelectItem(
                    value: null,
                    label: es ? 'Todo el sistema' : 'Whole system',
                  ),
                  for (final m in members)
                    PrismSelectItem(
                      value: m.id,
                      label: m.effectiveName(preferDisplayName: prefer),
                    ),
                ],
                onChanged: (v) => set(() => owner = v),
              ),
              const SizedBox(height: 12),
              PrismButton(
                label: color == null
                    ? tr(ctx, 'Pick a colour', 'Elegir color')
                    : tr(ctx, 'Change colour', 'Cambiar color'),
                icon: Icons.palette_outlined,
                onPressed: () async {
                  final c = await showPrismColorPicker(
                    context: ctx,
                    initial: Color(
                      color ?? moodGroupByKey(group)!.color.toARGB32(),
                    ),
                  );
                  if (c != null) set(() => color = c.toARGB32());
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (existing?.record != null)
                    Expanded(
                      child: PrismButton(
                        label: tr(ctx, 'Delete', 'Borrar'),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          await ref
                              .read(moodCenterActionsProvider)
                              .deleteRecord(existing!.record!);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                  if (existing?.record != null) const SizedBox(width: 8),
                  Expanded(
                    child: PrismButton(
                      label: tr(ctx, 'Save', 'Guardar'),
                      tone: PrismButtonTone.filled,
                      onPressed: () async {
                        if (name.text.trim().isEmpty) return;
                        await ref
                            .read(moodCenterActionsProvider)
                            .saveCustomMood(
                              existing: existing?.record,
                              label: name.text,
                              emoji: emoji,
                              color: color,
                              description: desc.text.trim().isEmpty
                                  ? null
                                  : desc.text.trim(),
                              group: group,
                              memberId: owner,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _InfluenceLibrary extends ConsumerWidget {
  const _InfluenceLibrary();

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    String? category,
  ) async {
    final label = await mediaAskTextLocal(
      context,
      title: tr(context, 'New influence', 'Nueva influencia'),
    );
    if (label == null || label.trim().isEmpty || !context.mounted) return;
    var cat = category;
    if (cat == null) {
      final c = await mediaAskTextLocal(
        context,
        title: tr(context, 'Category name', 'Nombre de la categoría'),
      );
      if (c == null || c.trim().isEmpty) return;
      cat = c.trim();
    }
    await ref.read(moodCenterActionsProvider).addInfluence(label, cat);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = moodEs(context);
    final all = ref.watch(moodInfluencesProvider(es));
    final cats = <(String, String)>[
      for (final (k, en, sp, _) in influenceCategories) (k, es ? sp : en),
      for (final c in {
        for (final i in all)
          if (i.custom && !influenceCategories.any((x) => x.$1 == i.category))
            i.category,
      })
        (c, c == 'custom' ? (es ? 'Tuyas' : 'Your own') : c),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (cat, label) in cats)
          MoodCard(
            title: label,
            trailing: PrismIconButton(
              icon: Icons.add,
              size: 32,
              tooltip: tr(context, 'Add', 'Añadir'),
              onPressed: () => _add(context, ref, cat),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final i in all.where((i) => i.category == cat))
                  PrismChip(
                    avatar: i.custom ? const Icon(Icons.close, size: 14) : null,
                    label: i.label,
                    selected: false,
                    onTap: i.custom
                        ? () => ref
                              .read(moodCenterActionsProvider)
                              .deleteRecord(i.record!)
                        : null,
                  ),
              ],
            ),
          ),
        PrismButton(
          label: tr(context, 'New category', 'Nueva categoría'),
          icon: Icons.create_new_folder_outlined,
          onPressed: () => _add(context, ref, null),
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            context,
            'Tap one of your own influences to remove it. Built-in ones stay.',
            'Toca una influencia tuya para quitarla. Las incluidas se quedan.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _QuestionLibrary extends ConsumerWidget {
  const _QuestionLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final qs = ref.watch(moodQuestionsProvider);
    final actions = ref.read(moodCenterActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Your own questions appear in the check-in’s “Your questions” section (on in Detailed mode, or add it in Custom mode).',
            'Tus preguntas aparecen en la sección «Tus preguntas» del registro (en modo Detallado, o añádela en Personalizado).',
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final q in qs)
          PrismListRow(
            padding: const EdgeInsets.symmetric(vertical: 6),
            leading: Icon(
              q.str('type') == 'scale' ? Icons.linear_scale : Icons.short_text,
            ),
            title: Text(q.title),
            subtitle: q.str('type') == 'scale'
                ? Text('${q.str('low') ?? ''} → ${q.str('high') ?? ''}')
                : null,
            trailing: PrismIconButton(
              icon: AppIcons.deleteOutline,
              size: 34,
              tooltip: tr(context, 'Delete', 'Borrar'),
              onPressed: () => actions.deleteRecord(q),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismButton(
                label: tr(context, 'Text question', 'Pregunta de texto'),
                icon: Icons.short_text,
                onPressed: () async {
                  final t = await mediaAskTextLocal(
                    context,
                    title: tr(context, 'Question', 'Pregunta'),
                  );
                  if (t != null && t.trim().isNotEmpty)
                    await actions.addQuestion(t);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                label: tr(context, 'Scale question', 'Pregunta de escala'),
                icon: Icons.linear_scale,
                onPressed: () async {
                  final t = await mediaAskTextLocal(
                    context,
                    title: tr(context, 'Question', 'Pregunta'),
                  );
                  if (t == null || t.trim().isEmpty || !context.mounted) return;
                  final low = await mediaAskTextLocal(
                    context,
                    title: tr(context, 'Label for 1', 'Etiqueta para 1'),
                  );
                  if (!context.mounted) return;
                  final high = await mediaAskTextLocal(
                    context,
                    title: tr(context, 'Label for 10', 'Etiqueta para 10'),
                  );
                  final r = await actions.addQuestion(t, type: 'scale');
                  await actions.saveRecord(
                    r.withFields({'low': low, 'high': high}),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Reflections ──────────────────────────────────────────────────────────────

const reflectionPrompts = <(String, String)>[
  (
    'What felt hardest today, and what helped even a little?',
    '¿Qué fue lo más difícil hoy y qué ayudó aunque fuera un poco?',
  ),
  (
    'What’s one thing you’d like someone to understand about how you feel?',
    '¿Qué te gustaría que alguien entendiera de cómo te sientes?',
  ),
  (
    'When did you feel most like yourself recently?',
    '¿Cuándo te sentiste más tú últimamente?',
  ),
  ('What do you need more of this week?', '¿Qué necesitas más esta semana?'),
  (
    'Is there a feeling that keeps coming back? What does it want?',
    '¿Hay un sentimiento que vuelve? ¿Qué quiere?',
  ),
  ('What’s something small that went okay?', '¿Qué cosa pequeña salió bien?'),
  (
    'How are things between headmates right now?',
    '¿Cómo van las cosas entre headmates ahora?',
  ),
  (
    'What would you say to a friend feeling this way?',
    '¿Qué le dirías a alguien que se sintiera así?',
  ),
];

class MoodReflectionsPage extends ConsumerWidget {
  const MoodReflectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final showPrivate = ref.watch(moodShowPrivateProvider);
    final rows =
        [
          for (final r
              in ref.watch(trackerKindProvider(MoodKind.reflection)).value ??
                  const <TrackerRecord>[])
            if (showPrivate || !r.isPrivate) r,
        ]..sort(
          (a, b) => (b.occurredAt ?? b.createdAt).compareTo(
            a.occurredAt ?? a.createdAt,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoodCard(
          title: tr(context, 'A prompt to start from', 'Una idea para empezar'),
          subtitle: tr(
            context,
            'Or write freely. Nothing here is graded.',
            'O escribe libremente. Aquí nada se evalúa.',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (en, sp) in reflectionPrompts.take(4))
                PrismListRow(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  leading: const Icon(Icons.edit_note),
                  title: Text(es ? sp : en),
                  onTap: () =>
                      editReflection(context, ref, prompt: es ? sp : en),
                ),
              const SizedBox(height: 6),
              PrismButton(
                label: tr(context, 'Write freely', 'Escribir libremente'),
                icon: Icons.edit_outlined,
                onPressed: () => editReflection(context, ref, prompt: ''),
              ),
            ],
          ),
        ),
        if (rows.isEmpty)
          Text(
            tr(
              context,
              'Your reflections will be kept here.',
              'Tus reflexiones se guardarán aquí.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        for (final r in rows)
          MoodCard(
            onTap: () => editReflection(context, ref, existing: r),
            title: r.title.isEmpty
                ? tr(context, 'Reflection', 'Reflexión')
                : r.title,
            trailing: r.isPrivate
                ? const Icon(Icons.lock_outline, size: 16)
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.body ?? '',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      DateFormat(
                        'd MMM y · HH:mm',
                      ).format((r.occurredAt ?? r.createdAt).toLocal()),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(width: 10),
                    if (r.memberId != null)
                      Flexible(child: MoodMemberTag(r.memberId)),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

Future<void> editReflection(
  BuildContext context,
  WidgetRef ref, {
  String prompt = '',
  TrackerRecord? existing,
}) async {
  final body = TextEditingController(text: existing?.body ?? '');
  var private = existing?.isPrivate ?? false;
  final title = existing?.title ?? prompt;
  await PrismSheet.showFullScreen<void>(
    context: context,
    builder: (ctx, scroll) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: Column(
          children: [
            PrismSheetTopBar(
              title: tr(ctx, 'Reflection', 'Reflexión'),
              trailing: PrismIconButton(
                icon: Icons.check,
                tooltip: tr(ctx, 'Save', 'Guardar'),
                onPressed: () async {
                  final a = ref.read(moodCenterActionsProvider);
                  if (body.text.trim().isEmpty) {
                    Navigator.of(ctx).pop();
                    return;
                  }
                  if (existing == null) {
                    await a.addReflection(
                      prompt: title,
                      body: body.text.trim(),
                      isPrivate: private,
                      memberId: ref
                          .read(moodVisibleEntriesProvider)
                          .firstOrNull
                          ?.memberId,
                    );
                  } else {
                    await a.saveRecord(
                      existing.copyWith(
                        body: body.text.trim(),
                        isPrivate: private,
                      ),
                    );
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                children: [
                  if (title.isNotEmpty)
                    Text(title, style: Theme.of(ctx).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  PrismTextField(
                    controller: body,
                    hintText: tr(
                      ctx,
                      'Write whatever comes',
                      'Escribe lo que salga',
                    ),
                    minLines: 8,
                    maxLines: 20,
                  ),
                  const SizedBox(height: 12),
                  PrismSwitchRow(
                    icon: Icons.lock_outline,
                    title: tr(ctx, 'Keep this private', 'Mantener privado'),
                    subtitle: tr(
                      ctx,
                      'Hidden until “Show private” is on, and left out of exports.',
                      'Oculto hasta activar «Mostrar privados» y fuera de las exportaciones.',
                    ),
                    value: private,
                    onChanged: (v) => set(() => private = v),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 12),
                    PrismButton(
                      label: tr(ctx, 'Delete reflection', 'Borrar reflexión'),
                      tone: PrismButtonTone.destructive,
                      onPressed: () async {
                        await ref
                            .read(moodCenterActionsProvider)
                            .deleteRecord(existing);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── Comfort Space ────────────────────────────────────────────────────────────

const comfortTypes = <(String, IconData, String, String, String)>[
  (
    'helps',
    Icons.favorite_outline,
    'Things that help',
    'Cosas que ayudan',
    'e.g. A warm drink, my weighted blanket',
  ),
  (
    'people',
    Icons.people_outline,
    'People I can reach out to',
    'Personas a las que acudir',
    'e.g. My sister, the group chat',
  ),
  (
    'place',
    Icons.cottage_outlined,
    'My safe place',
    'Mi lugar seguro',
    'Describe somewhere that feels calm',
  ),
  (
    'media',
    Icons.music_note_outlined,
    'Comfort songs & shows',
    'Canciones y series',
    'e.g. A playlist or a favourite episode',
  ),
  (
    'words',
    Icons.format_quote_outlined,
    'Kind words',
    'Palabras amables',
    'Something you’d like to hear right now',
  ),
];

class MoodComfortPage extends ConsumerWidget {
  const MoodComfortPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final items =
        ref.watch(trackerKindProvider(MoodKind.comfort)).value ??
        const <TrackerRecord>[];
    final latest = ref.watch(moodVisibleEntriesProvider).firstOrNull;
    final p = latest == null
        ? null
        : primaryEmotion(latest, ref.watch(moodMetaProvider)[latest.id]);
    final group = p == null
        ? null
        : moodGroupOf(p, customGroups: ref.watch(customMoodGroupsProvider)).key;
    final suggestion = switch (group) {
      'anxious' => tr(
        context,
        'Box breathing below can help slow things down.',
        'La respiración cuadrada de abajo puede ayudar a bajar el ritmo.',
      ),
      'disconnected' => tr(
        context,
        'The 5-4-3-2-1 senses exercise can help you feel more here.',
        'El ejercicio de los 5 sentidos puede ayudarte a sentirte más presente.',
      ),
      'sad' || 'vulnerable' => tr(
        context,
        'Your kind words and people are below whenever you want them.',
        'Tus palabras amables y personas están abajo cuando las quieras.',
      ),
      'angry' => tr(
        context,
        'A few slow breaths, or some space, might help.',
        'Unas respiraciones lentas, o algo de espacio, pueden ayudar.',
      ),
      'low' => tr(
        context,
        'Rest counts. Something from “Things that help” might be enough.',
        'Descansar cuenta. Algo de «Cosas que ayudan» puede bastar.',
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'A soft place to land. Use whatever helps, skip whatever doesn’t.',
            'Un lugar suave donde aterrizar. Usa lo que ayude y salta lo que no.',
          ),
          style: theme.textTheme.bodyMedium,
        ),
        if (suggestion != null) ...[
          const SizedBox(height: 8),
          Text(
            suggestion,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 12),
        const _BreathingCard(),
        const _GroundingCard(),
        for (final (type, icon, en, sp, hint) in comfortTypes)
          MoodCard(
            title: es ? sp : en,
            trailing: PrismIconButton(
              icon: Icons.add,
              size: 32,
              tooltip: tr(context, 'Add', 'Añadir'),
              onPressed: () async {
                final t = await mediaAskTextLocal(context, title: es ? sp : en);
                if (t == null || t.trim().isEmpty) return;
                await ref
                    .read(moodCenterActionsProvider)
                    .addComfort(kind: type, title: t);
              },
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in items.where((r) => r.str('type') == type))
                  PrismListRow(
                    dense: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    leading: Icon(
                      icon,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(r.title),
                    trailing: PrismIconButton(
                      icon: Icons.close,
                      size: 30,
                      tooltip: tr(context, 'Remove', 'Quitar'),
                      onPressed: () =>
                          ref.read(moodCenterActionsProvider).deleteRecord(r),
                    ),
                  ),
                if (!items.any((r) => r.str('type') == type))
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        Text(
          tr(
            context,
            'If you might be in danger, please contact local emergency services or someone you trust.',
            'Si puedes estar en peligro, contacta con los servicios de emergencia o con alguien de confianza.',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BreathingCard extends StatefulWidget {
  const _BreathingCard();

  @override
  State<_BreathingCard> createState() => _BreathingCardState();
}

class _BreathingCardState extends State<_BreathingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    return MoodCard(
      title: tr(context, 'Box breathing', 'Respiración cuadrada'),
      subtitle: tr(
        context,
        'In for 4, hold for 4, out for 4, hold for 4.',
        'Inspira 4, mantén 4, espira 4, mantén 4.',
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value * 4;
              final phase = v.floor().clamp(0, 3);
              final scale = switch (phase) {
                0 => v,
                1 => 1.0,
                2 => 1 - (v - 2),
                _ => 0.0,
              };
              final label = !_c.isAnimating
                  ? (es ? 'Listo cuando quieras' : 'Ready when you are')
                  : [
                      es ? 'Inspira' : 'Breathe in',
                      es ? 'Mantén' : 'Hold',
                      es ? 'Espira' : 'Breathe out',
                      es ? 'Mantén' : 'Hold',
                    ][phase];
              return SizedBox(
                height: 150,
                child: Center(
                  child: Container(
                    width: 70 + 70 * scale,
                    height: 70 + 70 * scale,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(
                        alpha: 0.16 + 0.12 * scale,
                      ),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ),
              );
            },
          ),
          PrismButton(
            label: _c.isAnimating
                ? tr(context, 'Stop', 'Parar')
                : tr(context, 'Start', 'Empezar'),
            icon: _c.isAnimating ? Icons.stop : Icons.play_arrow,
            onPressed: () => setState(() {
              if (_c.isAnimating) {
                _c.stop();
                _c.value = 0;
              } else {
                _c.repeat();
              }
            }),
          ),
        ],
      ),
    );
  }
}

class _GroundingCard extends StatefulWidget {
  const _GroundingCard();

  @override
  State<_GroundingCard> createState() => _GroundingCardState();
}

class _GroundingCardState extends State<_GroundingCard> {
  int _step = -1;
  static const _steps = <(String, String, String)>[
    ('👀', '5 things you can see', '5 cosas que puedes ver'),
    ('✋', '4 things you can touch', '4 cosas que puedes tocar'),
    ('👂', '3 things you can hear', '3 cosas que puedes oír'),
    ('👃', '2 things you can smell', '2 cosas que puedes oler'),
    ('👅', '1 thing you can taste', '1 cosa que puedes saborear'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    return MoodCard(
      title: tr(context, '5-4-3-2-1 senses', '5-4-3-2-1 sentidos'),
      subtitle: tr(
        context,
        'Notice what’s around you, one sense at a time.',
        'Fíjate en lo que te rodea, un sentido cada vez.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _steps.length; i++)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _step < 0 || i <= _step ? 1 : 0.35,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(_steps[i].$1, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        es ? _steps[i].$3 : _steps[i].$2,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    if (i < _step)
                      Icon(
                        Icons.check,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          PrismButton(
            label: _step < 0
                ? tr(context, 'Go step by step', 'Paso a paso')
                : (_step >= _steps.length - 1
                      ? tr(context, 'Start again', 'Empezar de nuevo')
                      : tr(context, 'Next', 'Siguiente')),
            onPressed: () => setState(
              () => _step = _step >= _steps.length - 1 ? 0 : _step + 1,
            ),
          ),
        ],
      ),
    );
  }
}
