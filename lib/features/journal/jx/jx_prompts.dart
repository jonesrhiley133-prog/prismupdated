// Prompts and Reflections tabs.
import 'dart:math' as math;

import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_entry.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Opens the right editor for a prompt (dream prompts open the dream log).
typedef JxPromptStarter = Future<void> Function(BuildContext context, JxPrompt prompt);

class JxPromptsTab extends ConsumerStatefulWidget {
  const JxPromptsTab({super.key, this.onDreamPrompt});
  final JxPromptStarter? onDreamPrompt;

  @override
  ConsumerState<JxPromptsTab> createState() => _JxPromptsTabState();
}

class _JxPromptsTabState extends ConsumerState<JxPromptsTab> {
  String _view = 'browse';
  String? _cat;
  int? _depth;
  final _search = TextEditingController();
  String _q = '';
  JxPrompt? _random;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _start(JxPrompt p) async {
    await ref.read(jxActionsProvider).usePrompt(p.id);
    if (!mounted) return;
    if (p.category == 'dreams' && widget.onDreamPrompt != null) {
      await widget.onDreamPrompt!(context, p);
    } else {
      await showJxEditor(context, prompt: p.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final s = ref.watch(jxSettingsProvider);
    final all = ref.watch(jxPromptsProvider);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final visible = [
      for (final p in all)
        if (!s.hiddenPromptCats.contains(p.category) && !s.hiddenPrompts.contains(p.id)) p,
    ];
    final daily = s.dailyPrompt ? jxDailyPrompt(all, DateTime.now(), s) : null;
    final byId = {for (final p in all) p.id: p};
    List<JxPrompt> list;
    switch (_view) {
      case 'favorites':
        list = [for (final id in s.favoritePrompts) ?byId[id]];
      case 'recent':
        list = [for (final id in s.recentPrompts) ?byId[id]];
      case 'mine':
        list = all.where((p) => !p.id.startsWith('p.')).toList();
      default:
        list = visible
            .where((p) => (_cat == null || p.category == _cat) && (_depth == null || p.depth == _depth))
            .toList();
    }
    if (_q.isNotEmpty) list = list.where((p) => p.text.toLowerCase().contains(_q)).toList();
    final cats = [
      for (final c in jxPromptCategories)
        if (!s.hiddenPromptCats.contains(c.id)) c,
      if (all.any((p) => p.category == 'custom'))
        const JxOption('custom', 'My prompts', 'Mis consignas', '⭐'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (daily != null)
          PrismSurface(
            padding: const EdgeInsets.all(16),
            tone: PrismSurfaceTone.strong,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'Today’s prompt', 'Consigna de hoy'),
                  style: t.labelLarge?.copyWith(color: cs.primary),
                ),
                const SizedBox(height: 6),
                Text(daily.text, style: t.titleMedium),
                const SizedBox(height: 4),
                Text(
                  tr(
                    context,
                    'Only if you feel like it — skipping is always fine.',
                    'Solo si te apetece; saltarla siempre está bien.',
                  ),
                  style: t.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    PrismButton(
                      label: tr(context, 'Write', 'Escribir'),
                      icon: Icons.edit_outlined,
                      tone: PrismButtonTone.filled,
                      onPressed: () => _start(daily),
                    ),
                    PrismButton(
                      label: s.favoritePrompts.contains(daily.id)
                          ? tr(context, 'Saved', 'Guardada')
                          : tr(context, 'Save', 'Guardar'),
                      icon: s.favoritePrompts.contains(daily.id) ? Icons.star : Icons.star_border,
                      onPressed: () => ref.read(jxActionsProvider).toggleFavoritePrompt(daily.id),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        PrismSurface(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(tr(context, 'Random prompt', 'Consigna al azar'), style: t.titleSmall),
                  ),
                  PrismButton(
                    label: tr(context, 'Shuffle', 'Otra'),
                    icon: Icons.casino_outlined,
                    density: PrismControlDensity.compact,
                    onPressed: () {
                      final pool = _cat == null ? visible : visible.where((p) => p.category == _cat).toList();
                      if (pool.isNotEmpty) setState(() => _random = pool[math.Random().nextInt(pool.length)]);
                    },
                  ),
                ],
              ),
              if (_random != null) ...[
                const SizedBox(height: 8),
                Text(_random!.text, style: t.bodyLarge),
                const SizedBox(height: 8),
                PrismButton(
                  label: tr(context, 'Write about this', 'Escribir sobre esto'),
                  onPressed: () => _start(_random!),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'browse', label: tr(context, 'Browse', 'Explorar')),
            PrismSegment(value: 'favorites', label: tr(context, 'Saved', 'Guardadas')),
            PrismSegment(value: 'recent', label: tr(context, 'Recent', 'Recientes')),
            PrismSegment(value: 'mine', label: tr(context, 'Mine', 'Mías')),
          ],
          selected: _view,
          onChanged: (v) => setState(() => _view = v),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _search,
                hintText: tr(
                  context,
                  'Search ${visible.length} prompts',
                  'Buscar entre ${visible.length} consignas',
                ),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              ),
            ),
            const SizedBox(width: 8),
            PrismIconButton(
              icon: Icons.add,
              tooltip: tr(context, 'New prompt', 'Nueva consigna'),
              onPressed: () => _editPrompt(null),
            ),
            PrismIconButton(
              icon: Icons.tune,
              tooltip: tr(context, 'Prompt settings', 'Ajustes de consignas'),
              onPressed: _settings,
            ),
          ],
        ),
        if (_view == 'browse') ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: tr(context, 'All', 'Todas'),
                    selected: _cat == null,
                    onTap: () => setState(() => _cat = null),
                  ),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: '${c.emoji} ${c.label(es)}',
                      selected: _cat == c.id,
                      onTap: () => setState(() => _cat = _cat == c.id ? null : c.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final (d, en, esL) in [
                (1, 'Light', 'Ligera'),
                (2, 'Medium', 'Media'),
                (3, 'Deep', 'Profunda'),
              ])
                PrismChip(
                  label: tr(context, en, esL),
                  selected: _depth == d,
                  onTap: () => setState(() => _depth = _depth == d ? null : d),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        SectionSwitcher(
          id: _view,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _view == 'favorites'
                          ? tr(
                              context,
                              'Star prompts to save them here.',
                              'Marca consignas con estrella para guardarlas aquí.',
                            )
                          : tr(context, 'No prompts here.', 'No hay consignas aquí.'),
                      textAlign: TextAlign.center,
                      style: t.bodySmall,
                    ),
                  ),
                for (final p in list.take(120))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: PrismSurface(
                      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                      onTap: () => _start(p),
                      child: Row(
                        children: [
                          Text(
                            jxPromptCategories.where((c) => c.id == p.category).firstOrNull?.emoji ?? '⭐',
                            style: const TextStyle(fontSize: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(p.text, style: t.bodyMedium)),
                          PrismIconButton(
                            icon: s.favoritePrompts.contains(p.id) ? Icons.star : Icons.star_border,
                            size: 36,
                            iconSize: 20,
                            tooltip: tr(context, 'Save', 'Guardar'),
                            onPressed: () => ref.read(jxActionsProvider).toggleFavoritePrompt(p.id),
                          ),
                          PrismPopupMenu<String>(
                            icon: Icons.more_vert,
                            items: [
                              if (!p.id.startsWith('p.'))
                                PrismMenuItem(
                                  value: 'edit',
                                  label: tr(context, 'Edit', 'Editar'),
                                  icon: Icons.edit_outlined,
                                ),
                              PrismMenuItem(
                                value: 'hide',
                                label: tr(context, 'Hide this prompt', 'Ocultar esta consigna'),
                                icon: Icons.visibility_off_outlined,
                              ),
                              if (!p.id.startsWith('p.'))
                                PrismMenuItem(
                                  value: 'delete',
                                  label: tr(context, 'Delete', 'Eliminar'),
                                  icon: Icons.delete_outline,
                                  destructive: true,
                                ),
                            ],
                            onSelected: (v) async {
                              final a = ref.read(jxActionsProvider);
                              switch (v) {
                                case 'edit':
                                  await _editPrompt(p);
                                case 'hide':
                                  await a.saveSettings({
                                    'hidePrompts': [...s.hiddenPrompts, p.id],
                                  });
                                case 'delete':
                                  await a.purge(p.id);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editPrompt(JxPrompt? p) async {
    final text = TextEditingController(text: p?.text ?? '');
    var cat = p?.category ?? 'custom';
    var depth = p?.depth ?? 1;
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: p == null
          ? tr(context, 'New prompt', 'Nueva consigna')
          : tr(context, 'Edit prompt', 'Editar consigna'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(
              controller: text,
              labelText: tr(ctx, 'Prompt', 'Consigna'),
              minLines: 2,
              maxLines: 5,
              autofocus: true,
            ),
            const SizedBox(height: 8),
            PrismSelect<String>(
              labelText: tr(ctx, 'Category', 'Categoría'),
              value: cat,
              items: [
                PrismSelectItem(value: 'custom', label: '⭐ ${tr(ctx, 'My prompts', 'Mis consignas')}'),
                for (final c in jxPromptCategories)
                  PrismSelectItem(value: c.id, label: '${c.emoji} ${c.label(jxEs(ctx))}'),
              ],
              onChanged: (v) => set(() => cat = v ?? 'custom'),
            ),
            const SizedBox(height: 8),
            PrismSegmentedControl<int>(
              segments: [
                PrismSegment(value: 1, label: tr(ctx, 'Light', 'Ligera')),
                PrismSegment(value: 2, label: tr(ctx, 'Medium', 'Media')),
                PrismSegment(value: 3, label: tr(ctx, 'Deep', 'Profunda')),
              ],
              selected: depth,
              onChanged: (v) => set(() => depth = v),
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok == true && text.text.trim().isNotEmpty) {
      final a = ref.read(jxActionsProvider);
      if (p == null) {
        await a.createItem(JxKind.prompt, text.text, fields: {'cat': cat, 'depth': '$depth'});
      } else {
        final r = ref.read(jxItemsProvider(JxKind.prompt)).firstWhere((x) => x.id == p.id).r;
        await a.save(r.copyWith(title: text.text.trim()).withFields({'cat': cat, 'depth': '$depth'}));
      }
    }
    text.dispose();
  }

  Future<void> _settings() => PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Prompt settings', 'Ajustes de consignas'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(jxSettingsProvider);
        final a = ref.read(jxActionsProvider);
        final es = jxEs(ctx);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismSwitchRow(
              title: tr(ctx, 'Show a daily prompt', 'Mostrar consigna diaria'),
              value: s.dailyPrompt,
              onChanged: (v) => a.saveSettings({'noDailyPrompt': v ? null : true}),
            ),
            if (s.hiddenPrompts.isNotEmpty)
              PrismListRow(
                title: Text(
                  tr(
                    ctx,
                    'Show ${s.hiddenPrompts.length} hidden prompts again',
                    'Volver a mostrar ${s.hiddenPrompts.length} consignas ocultas',
                  ),
                ),
                onTap: () => a.saveSettings({'hidePrompts': null}),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Text(tr(ctx, 'Categories', 'Categorías'), style: Theme.of(ctx).textTheme.labelLarge),
            ),
            for (final c in jxPromptCategories)
              PrismSwitchRow(
                title: '${c.emoji} ${c.label(es)}',
                value: !s.hiddenPromptCats.contains(c.id),
                onChanged: (v) {
                  final h = {...s.hiddenPromptCats};
                  v ? h.remove(c.id) : h.add(c.id);
                  a.saveSettings({'hidePromptCats': h.toList()});
                },
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  ctx,
                  'Each headmate can have their own prompt choices: switch who is fronting and change them here.',
                  'Cada integrante puede tener sus propias preferencias: cambia quién está al frente y ajústalas aquí.',
                ),
                style: Theme.of(ctx).textTheme.labelSmall,
              ),
            ),
          ],
        );
      },
    ),
  );
}

// ── Reflections ──────────────────────────────────────────────────────────────

class JxReflectionsTab extends ConsumerStatefulWidget {
  const JxReflectionsTab({super.key, this.openDream});
  final void Function(BuildContext, String)? openDream;

  @override
  ConsumerState<JxReflectionsTab> createState() => _JxReflectionsTabState();
}

class _JxReflectionsTabState extends ConsumerState<JxReflectionsTab> {
  String? _kind;
  bool _fav = false;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final s = ref.watch(jxSettingsProvider);
    final all = ref.watch(jxReflectionsProvider)..sort((a, b) => b.at.compareTo(a.at));
    final list = all.where((r) => (_kind == null || r.kind == _kind) && (!_fav || r.favorite)).toList();
    final now = DateTime.now();
    final entries = ref.watch(jxEntriesProvider);
    final dreams = ref.watch(jxDreamsProvider);
    final otd = s.resurfacing ? jxOnThisDay(entries, now) : const <JxEntry>[];
    final otdDreams = s.resurfacing
        ? dreams
              .where(
                (d) => d.at.month == now.month && d.at.day == now.day && d.at.year < now.year && !d.isPrivate,
              )
              .toList()
        : const <JxDream>[];
    final otdReflections = s.resurfacing
        ? all
              .where(
                (r) =>
                    r.at.month == now.month &&
                    r.at.day == now.day &&
                    r.at.year < now.year &&
                    !r.noResurface &&
                    !r.isPrivate,
              )
              .toList()
        : const <JxReflection>[];
    final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final weekEntries = entries.where((e) => !e.at.isBefore(weekStart)).length;
    final hasWeekly = all.any((r) => r.kind == 'weekly' && !r.at.isBefore(weekStart));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Look back on entries and dreams without changing them. Reflections can link to several entries.',
            'Mira atrás sin cambiar tus entradas ni sueños. Una reflexión puede enlazar varias entradas.',
          ),
          style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in ['daily', 'weekly', 'monthly', 'yearly', 'milestone', 'shared'])
              PrismButton(
                label:
                    '${jxReflectionKinds.firstWhere((x) => x.id == k).emoji} ${jxLabel(jxReflectionKinds, k, es)}',
                onPressed: () => jxAddReflection(context, ref, kind: k),
              ),
            PrismButton(
              label: tr(context, 'About entries…', 'Sobre entradas…'),
              icon: Icons.link,
              onPressed: () => _aboutEntries(context),
            ),
          ],
        ),
        if (!hasWeekly && weekEntries > 0) ...[
          const SizedBox(height: 12),
          PrismSurface(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Text('📅', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(
                      context,
                      'You wrote $weekEntries entries this week. Want to look back?',
                      'Escribiste $weekEntries entradas esta semana. ¿Quieres mirar atrás?',
                    ),
                    style: t.bodyMedium,
                  ),
                ),
                PrismButton(
                  label: tr(context, 'Reflect', 'Reflexionar'),
                  density: PrismControlDensity.compact,
                  onPressed: () => jxAddReflection(
                    context,
                    ref,
                    kind: 'weekly',
                    links: [
                      for (final e in entries)
                        if (!e.at.isBefore(weekStart)) e.id,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (otd.isNotEmpty || otdDreams.isNotEmpty || otdReflections.isNotEmpty) ...[
          JxSectionTitle(tr(context, 'On this day', 'Un día como hoy')),
          for (final e in otd)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: JxEntryCard(
                entry: e,
                style: JxCardStyle.compact,
                onTap: () => showJxEntry(context, e.id),
              ),
            ),
          for (final d in otdDreams)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                onTap: () => widget.openDream?.call(context, d.id),
                child: Row(
                  children: [
                    const Text('🌙', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(d.displayTitle(es), style: t.titleSmall)),
                    Text('${now.year - d.at.year}y', style: t.labelSmall),
                  ],
                ),
              ),
            ),
          for (final r in otdReflections) JxReflectionCard(reflection: r, showLinks: true),
        ],
        JxSectionTitle(tr(context, 'Your reflections', 'Tus reflexiones')),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: tr(context, 'All', 'Todas'),
                  selected: _kind == null && !_fav,
                  onTap: () => setState(() {
                    _kind = null;
                    _fav = false;
                  }),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: '⭐ ${tr(context, 'Favorites', 'Favoritas')}',
                  selected: _fav,
                  onTap: () => setState(() => _fav = !_fav),
                ),
              ),
              for (final k in jxReflectionKinds)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: '${k.emoji} ${k.label(es)}',
                    selected: _kind == k.id,
                    onTap: () => setState(() => _kind = _kind == k.id ? null : k.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          EmptyState(
            icon: const Icon(Icons.self_improvement),
            title: tr(context, 'No reflections yet', 'Aún no hay reflexiones'),
            subtitle: tr(
              context,
              'Reflections are optional. Add one whenever you want.',
              'Las reflexiones son opcionales. Añade una cuando quieras.',
            ),
          ),
        for (final r in list.take(60)) JxReflectionCard(reflection: r, showLinks: true),
      ],
    );
  }

  Future<void> _aboutEntries(BuildContext context) async {
    final entries = ref.read(jxEntriesProvider).take(80).toList();
    final picked = <String>{};
    final es = jxEs(context);
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: tr(context, 'Choose entries', 'Elige entradas'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in entries)
              PrismListRow(
                title: Text(e.displayTitle(es), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(jxDateLabel(ctx, e.at, time: false)),
                trailing: Icon(picked.contains(e.id) ? Icons.check_circle : Icons.circle_outlined),
                onTap: () => set(() => picked.contains(e.id) ? picked.remove(e.id) : picked.add(e.id)),
              ),
            const SizedBox(height: 8),
            PrismButton(
              label: tr(ctx, 'Next', 'Siguiente'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok == true && picked.isNotEmpty && context.mounted) {
      await jxAddReflection(context, ref, kind: 'entry', links: picked.toList());
    }
  }
}
