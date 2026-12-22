import 'dart:convert';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/experiences/export_kit.dart';
import 'package:prism_plurality/features/polls/hub/poll_card.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/hub/poll_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Plain page frame for Polls sub-pages.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.child, this.actions = const [], this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => PrismPageScaffold(
    topBar: PrismTopBar(title: title, subtitle: subtitle, actions: actions),
    topBarMaxWidth: PrismTokens.contentMaxWidth,
    bodyPadding: EdgeInsets.zero,
    body: ClampedBody(child: child),
  );
}

// ─────────────────────────────── Calendar ───────────────────────────────────

/// What happens on a day for a poll.
enum _DayEvent { opens, closes, created }

/// A month grid showing when polls open, close or were created.
class PollCalendarView extends ConsumerStatefulWidget {
  const PollCalendarView({super.key, required this.polls});
  final List<PollView> polls;
  @override
  ConsumerState<PollCalendarView> createState() => _PollCalendarViewState();
}

class _PollCalendarViewState extends ConsumerState<PollCalendarView> {
  late DateTime _month;
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month);
    _day = DateTime(n.year, n.month, n.day);
  }

  static DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

  Map<DateTime, List<(PollView, _DayEvent)>> _events() {
    final out = <DateTime, List<(PollView, _DayEvent)>>{};
    for (final p in widget.polls) {
      final open = p.opensAt;
      if (open != null) (out[_d(open)] ??= []).add((p, _DayEvent.opens));
      if (p.closesAt != null) (out[_d(p.closesAt!)] ??= []).add((p, _DayEvent.closes));
      if (open == null) (out[_d(p.poll.createdAt)] ??= []).add((p, _DayEvent.created));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = _events();
    final first = DateTime(_month.year, _month.month);
    final lead = (first.weekday - DateTime.monday) % 7;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final loc = MaterialLocalizations.of(context);
    final today = _d(DateTime.now());
    final names = [for (var i = 0; i < 7; i++) loc.narrowWeekdays[(i + 1) % 7]];
    final dayList = _day == null ? const <(PollView, _DayEvent)>[] : (events[_day!] ?? const []);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrismSurface(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            PrismIconButton(icon: PhosphorIcons.caretLeft(), tooltip: tr(context, 'Previous month', 'Mes anterior'), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
            Expanded(child: Text(loc.formatMonthYear(_month), textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            PrismIconButton(icon: PhosphorIcons.caretRight(), tooltip: tr(context, 'Next month', 'Mes siguiente'), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
          ]),
          const SizedBox(height: 6),
          Row(children: [for (final n in names) Expanded(child: Text(n, textAlign: TextAlign.center, style: theme.textTheme.labelSmall))]),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.95,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var d = 1; d <= days; d++)
                () {
                  final day = DateTime(_month.year, _month.month, d);
                  final ev = events[day] ?? const [];
                  final selected = _day == day;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: '${loc.formatFullDate(day)}, ${tr(context, '${ev.length} poll events', '${ev.length} eventos')}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _day = day),
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: selected ? theme.colorScheme.primary.withValues(alpha: 0.18) : null,
                          borderRadius: BorderRadius.circular(10),
                          border: day == today ? Border.all(color: theme.colorScheme.primary) : null,
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$d', style: theme.textTheme.bodySmall?.copyWith(fontWeight: ev.isEmpty ? null : FontWeight.w700)),
                          const SizedBox(height: 2),
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            for (final kind in _DayEvent.values)
                              if (ev.any((e) => e.$2 == kind))
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(horizontal: 1),
                                  decoration: BoxDecoration(
                                    shape: kind == _DayEvent.closes ? BoxShape.rectangle : BoxShape.circle,
                                    color: switch (kind) {
                                      _DayEvent.opens => theme.colorScheme.tertiary,
                                      _DayEvent.closes => theme.colorScheme.error,
                                      _DayEvent.created => theme.colorScheme.primary,
                                    },
                                  ),
                                ),
                          ]),
                        ]),
                      ),
                    ),
                  );
                }(),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 12, children: [
            PollMetaItem(icon: PhosphorIcons.circle(PhosphorIconsStyle.fill), text: tr(context, 'Created', 'Creada')),
            PollMetaItem(icon: PhosphorIcons.calendarPlus(), text: tr(context, 'Opens', 'Abre')),
            PollMetaItem(icon: PhosphorIcons.square(PhosphorIconsStyle.fill), text: tr(context, 'Closes', 'Cierra')),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      if (_day != null) PollSectionTitle(loc.formatFullDate(_day!), icon: PhosphorIcons.calendarBlank()),
      if (_day != null && dayList.isEmpty) Text(tr(context, 'Nothing on this day.', 'Nada este día.')),
      for (final (p, kind) in dayList)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PrismSurface(
            padding: const EdgeInsets.all(12),
            onTap: () => context.push(AppRoutePaths.poll(p.id)),
            child: Row(children: [
              Icon(switch (kind) {
                _DayEvent.opens => PhosphorIcons.calendarPlus(),
                _DayEvent.closes => PhosphorIcons.calendarX(),
                _DayEvent.created => PhosphorIcons.sparkle(),
              }, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(p.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
              Text(
                switch (kind) {
                  _DayEvent.opens => tr(context, 'Opens ${fmtTime(context, p.opensAt!)}', 'Abre ${fmtTime(context, p.opensAt!)}'),
                  _DayEvent.closes => tr(context, 'Closes ${fmtTime(context, p.closesAt!)}', 'Cierra ${fmtTime(context, p.closesAt!)}'),
                  _DayEvent.created => tr(context, 'Created', 'Creada'),
                },
                style: theme.textTheme.labelMedium,
              ),
            ]),
          ),
        ),
    ]);
  }
}

class PollCalendarPage extends ConsumerWidget {
  const PollCalendarPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final polls = ref.watch(pollViewsProvider).where((p) => !p.meta.archived).toList();
    return _Page(
      title: tr(context, 'Poll calendar', 'Calendario de encuestas'),
      child: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24), children: [PollCalendarView(polls: polls)]),
    );
  }
}

// ─────────────────────────────── Collections ────────────────────────────────

class PollCollectionsPage extends ConsumerWidget {
  const PollCollectionsPage({super.key, this.parent});
  final String? parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cols = ref.watch(pollCollectionsProvider);
    final here = cols.where((c) => c.id == parent).firstOrNull;
    final children = [for (final c in cols) if (c.str('parent') == parent) c];
    final polls = parent == null ? const <PollView>[] : ref.watch(pollViewsProvider).where((p) => p.meta.collections.contains(parent)).toList();
    final a = ref.read(pollActionsProvider);
    final theme = Theme.of(context);
    int count(String id) {
      final ids = {id};
      var grew = true;
      while (grew) {
        grew = false;
        for (final c in cols) {
          if (ids.contains(c.str('parent')) && ids.add(c.id)) grew = true;
        }
      }
      return ref.read(pollViewsProvider).where((p) => p.meta.collections.any(ids.contains)).length;
    }

    return _Page(
      title: here?.title ?? tr(context, 'Collections', 'Colecciones'),
      subtitle: here == null ? null : collectionPath(cols, here),
      actions: [
        PrismTopBarAction(
          icon: AppIcons.add,
          tooltip: parent == null ? tr(context, 'New collection', 'Nueva colección') : tr(context, 'New sub-collection', 'Nueva subcolección'),
          onPressed: () async {
            final name = await askPollText(context, tr(context, 'Collection name', 'Nombre de la colección'));
            if (name != null && name.isNotEmpty) await a.createCollection(name, parent: parent);
          },
        ),
        if (here != null)
          PrismTopBarAction(icon: PhosphorIcons.dotsThreeVertical(), tooltip: tr(context, 'Collection actions', 'Acciones'), onPressed: () => _collectionMenu(context, ref, here)),
      ],
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
        children: [
          if (children.isEmpty && polls.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                parent == null
                    ? tr(context, 'Group polls into collections — like “House rules” or “Holiday plans”. Collections can hold other collections.', 'Agrupa encuestas en colecciones, como “Normas de casa” o “Vacaciones”. Pueden contener otras colecciones.')
                    : tr(context, 'Empty. Add polls from a poll’s menu › Add to collection.', 'Vacía. Añade encuestas desde su menú › Añadir a colección.'),
                textAlign: TextAlign.center,
              ),
            ),
          for (final (i, c) in children.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PrismSurface(
                padding: const EdgeInsets.all(12),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PollCollectionsPage(parent: c.id))),
                child: Row(children: [
                  Icon(PhosphorIcons.folderSimple(), color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                      Text(tr(context, '${count(c.id)} polls', '${count(c.id)} encuestas'), style: theme.textTheme.bodySmall),
                    ]),
                  ),
                  PrismIconButton(icon: PhosphorIcons.arrowUp(), size: 32, tooltip: tr(context, 'Move up', 'Subir'), enabled: i > 0, onPressed: () => _swap(ref, children, i, i - 1)),
                  PrismIconButton(icon: PhosphorIcons.arrowDown(), size: 32, tooltip: tr(context, 'Move down', 'Bajar'), enabled: i < children.length - 1, onPressed: () => _swap(ref, children, i, i + 1)),
                  PrismIconButton(icon: PhosphorIcons.dotsThreeVertical(), size: 32, tooltip: tr(context, 'Collection actions', 'Acciones'), onPressed: () => _collectionMenu(context, ref, c)),
                ]),
              ),
            ),
          if (polls.isNotEmpty) ...[
            const SizedBox(height: 8),
            PollSectionTitle(tr(context, 'Polls', 'Encuestas'), icon: PhosphorIcons.chartBar()),
            for (final p in polls) Padding(padding: const EdgeInsets.only(bottom: 8), child: PollCard(pollId: p.id, layout: PollLayout.compact)),
          ],
        ],
      ),
    );
  }

  Future<void> _swap(WidgetRef ref, List<TrackerRecord> list, int a, int b) async {
    final ordered = [...list];
    ordered.insert(b, ordered.removeAt(a));
    final act = ref.read(pollActionsProvider);
    for (final (i, c) in ordered.indexed) {
      if (c.sortOrder != i) await act.saveRecord(c.copyWith(sortOrder: i));
    }
  }

  void _collectionMenu(BuildContext context, WidgetRef ref, TrackerRecord c) {
    final a = ref.read(pollActionsProvider);
    showPollActionSheet(context, title: c.title, actions: [
      PollAction(PhosphorIcons.pencilSimple(), tr(context, 'Rename', 'Renombrar'), () async {
        final name = await askPollText(context, tr(context, 'Collection name', 'Nombre de la colección'), initial: c.title);
        if (name != null && name.isNotEmpty) await a.saveRecord(c.copyWith(title: name));
      }),
      PollAction(PhosphorIcons.arrowsOutCardinal(), tr(context, 'Move into…', 'Mover a…'), () async {
        final cols = ref.read(pollCollectionsProvider);
        // Can't move into itself or its own descendants.
        final banned = {c.id};
        var grew = true;
        while (grew) {
          grew = false;
          for (final x in cols) {
            if (banned.contains(x.str('parent')) && banned.add(x.id)) grew = true;
          }
        }
        String? target = '';
        await PrismSheet.show(
          context: context,
          title: tr(context, 'Move “${c.title}” into', 'Mover “${c.title}” a'),
          builder: (ctx) => Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
              PrismListRow(leading: Icon(PhosphorIcons.house()), title: Text(tr(ctx, 'Top level', 'Nivel superior')), onTap: () {
                target = null;
                Navigator.of(ctx).pop();
              }),
              for (final x in cols)
                if (!banned.contains(x.id))
                  PrismListRow(leading: Icon(PhosphorIcons.folderSimple()), title: Text(collectionPath(cols, x)), onTap: () {
                    target = x.id;
                    Navigator.of(ctx).pop();
                  }),
            ]),
          ),
        );
        if (target != '') await a.saveRecord(c.withFields({'parent': target}));
      }),
      PollAction(PhosphorIcons.trash(), tr(context, 'Delete collection', 'Eliminar colección'), destructive: true, () async {
        if (!await PrismDialog.confirm(
          context: context,
          title: tr(context, 'Delete “${c.title}”?', '¿Eliminar “${c.title}”?'),
          message: tr(context, 'Polls inside stay; sub-collections move up a level.', 'Las encuestas se quedan; las subcolecciones suben un nivel.'),
          confirmLabel: tr(context, 'Delete', 'Eliminar'),
          destructive: true,
        )) {
          return;
        }
        for (final x in ref.read(pollCollectionsProvider)) {
          if (x.str('parent') == c.id) await a.saveRecord(x.withFields({'parent': c.str('parent')}));
        }
        for (final pv in ref.read(pollViewsProvider)) {
          if (pv.meta.collections.contains(c.id)) await a.setCollections(pv, [...pv.meta.collections]..remove(c.id));
        }
        await a.deleteRecord(c.id);
        if (context.mounted && parent == c.id) Navigator.of(context).pop();
      }),
    ]);
  }
}

// ─────────────────────────────── Categories ─────────────────────────────────

class PollCategoriesPage extends ConsumerWidget {
  const PollCategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(pollSettingsProvider);
    final customs = ref.watch(pollRecordsProvider)[PollKind.category]!;
    final a = ref.read(pollActionsProvider);
    final theme = Theme.of(context);
    final polls = ref.watch(pollViewsProvider);
    int used(String id) => polls.where((p) => p.meta.category == id).length;
    return _Page(
      title: tr(context, 'Categories', 'Categorías'),
      actions: [PrismTopBarAction(icon: AppIcons.add, tooltip: tr(context, 'New category', 'Nueva categoría'), onPressed: () => editPollCategory(context, ref))],
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
        children: [
          if (customs.isNotEmpty) ...[
            PollSectionTitle(tr(context, 'Your categories', 'Tus categorías'), icon: PhosphorIcons.userCircle()),
            for (final r in customs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PrismSurface(
                  padding: const EdgeInsets.all(12),
                  onTap: () => editPollCategory(context, ref, record: r),
                  child: Row(children: [
                    CircleAvatar(radius: 16, backgroundColor: Color(r.integer('color') ?? 0xFF8E7CC3).withValues(alpha: 0.25), child: Text(r.str('emoji') ?? '🏷️')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                        Text(r.str('desc') ?? tr(context, '${used(r.id)} polls', '${used(r.id)} encuestas'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      ]),
                    ),
                    Icon(PhosphorIcons.caretRight(), size: 16),
                  ]),
                ),
              ),
            const SizedBox(height: 8),
          ],
          PollSectionTitle(tr(context, 'Built-in categories', 'Categorías incluidas'), icon: PhosphorIcons.sparkle()),
          Text(tr(context, 'Hide the ones you don’t use. Polls keep their category.', 'Oculta las que no uses. Las encuestas mantienen su categoría.'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          for (final c in builtinPollCategories)
            PrismSwitchRow(
              title: tr(context, c.en, c.es),
              subtitle: tr(context, '${used(c.id)} polls', '${used(c.id)} encuestas'),
              icon: c.icon,
              iconColor: Color(c.color),
              value: !s.hiddenCategories.contains(c.id),
              onChanged: (v) => a.saveSettings({'hiddenCategories': v ? ([...s.hiddenCategories]..remove(c.id)) : [...s.hiddenCategories, c.id]}),
            ),
        ],
      ),
    );
  }
}

/// Create or edit a custom category.
Future<void> editPollCategory(BuildContext context, WidgetRef ref, {TrackerRecord? record}) async {
  final name = TextEditingController(text: record?.title ?? '');
  final emoji = TextEditingController(text: record?.str('emoji') ?? '');
  final desc = TextEditingController(text: record?.str('desc') ?? '');
  var color = record?.integer('color') ?? colorChoices.first;
  var banner = record?.str('banner');
  final a = ref.read(pollActionsProvider);
  await PrismSheet.show(
    context: context,
    title: record == null ? tr(context, 'New category', 'Nueva categoría') : tr(context, 'Edit category', 'Editar categoría'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Flexible(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PrismTextField(controller: name, labelText: tr(ctx, 'Name', 'Nombre')),
            const SizedBox(height: 8),
            PrismTextField(controller: emoji, labelText: tr(ctx, 'Emoji', 'Emoji'), maxLength: 8),
            const SizedBox(height: 8),
            PrismTextField(controller: desc, labelText: tr(ctx, 'Description', 'Descripción'), maxLines: 3, minLines: 1),
            const SizedBox(height: 10),
            ColorChoiceRow(value: color, onChanged: (c) => set(() => color = c)),
            const SizedBox(height: 10),
            Row(children: [
              PrismButton(
                label: banner == null ? tr(ctx, 'Add banner image', 'Añadir imagen') : tr(ctx, 'Change banner', 'Cambiar imagen'),
                icon: PhosphorIcons.image(),
                onPressed: () async {
                  final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
                  if (id != null) set(() => banner = id);
                },
              ),
              if (banner != null) ...[const SizedBox(width: 8), PrismButton(label: tr(ctx, 'Remove', 'Quitar'), icon: PhosphorIcons.x(), onPressed: () => set(() => banner = null))],
            ]),
            if (banner != null) ...[const SizedBox(height: 8), ClipRRect(borderRadius: BorderRadius.circular(10), child: PrismMediaView(id: banner!, height: 90, width: double.infinity))],
            const SizedBox(height: 14),
            Row(children: [
              if (record != null)
                PrismButton(
                  label: tr(ctx, 'Delete', 'Eliminar'),
                  icon: PhosphorIcons.trash(),
                  onPressed: () async {
                    if (await PrismDialog.confirm(context: ctx, title: tr(ctx, 'Delete this category?', '¿Eliminar la categoría?'), message: tr(ctx, 'Polls using it become uncategorised.', 'Sus encuestas quedarán sin categoría.'), confirmLabel: tr(ctx, 'Delete', 'Eliminar'), destructive: true)) {
                      for (final pv in ref.read(pollViewsProvider)) {
                        if (pv.meta.category == record.id) await a.updateMeta(pv.id, {'category': null});
                      }
                      await a.deleteRecord(record.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    }
                  },
                ),
              const Spacer(),
              PrismButton(
                label: tr(ctx, 'Save', 'Guardar'),
                tone: PrismButtonTone.filled,
                onPressed: () async {
                  final n = name.text.trim();
                  if (n.isEmpty) return;
                  final e = emoji.text.trim();
                  final d = desc.text.trim();
                  if (record == null) {
                    final r = await a.createCategory(n, color: color, emoji: e.isEmpty ? null : e, description: d.isEmpty ? null : d);
                    if (banner != null) await a.saveRecord(r.withFields({'banner': banner}));
                  } else {
                    await a.saveRecord(record.copyWith(title: n).withFields({'color': color, 'emoji': e.isEmpty ? null : e, 'desc': d.isEmpty ? null : d, 'banner': banner}));
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
  name.dispose();
  emoji.dispose();
  desc.dispose();
}

// ─────────────────────────────── Trash ──────────────────────────────────────

class PollTrashPage extends ConsumerWidget {
  const PollTrashPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trash = ref.watch(pollTrashProvider);
    final a = ref.read(pollActionsProvider);
    final theme = Theme.of(context);
    return _Page(
      title: tr(context, 'Trash', 'Papelera'),
      subtitle: tr(context, 'Emptied automatically after 30 days', 'Se vacía sola a los 30 días'),
      actions: [
        if (trash.isNotEmpty)
          PrismTopBarAction(
            icon: PhosphorIcons.trash(),
            tooltip: tr(context, 'Empty trash', 'Vaciar papelera'),
            onPressed: () async {
              if (!await PrismDialog.confirm(context: context, title: tr(context, 'Delete ${trash.length} polls forever?', '¿Eliminar ${trash.length} encuestas para siempre?'), message: tr(context, 'Their votes and discussions are deleted too. This can’t be undone.', 'También sus votos y debates. No se puede deshacer.'), confirmLabel: tr(context, 'Delete forever', 'Eliminar'), destructive: true)) return;
              for (final p in trash) {
                await a.purgePoll(p);
              }
            },
          ),
      ],
      child: trash.isEmpty
          ? Center(child: Text(tr(context, 'The trash is empty.', 'La papelera está vacía.')))
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
              children: [
                for (final p in trash)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PrismSurface(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Icon(pollFormatIcon(p.format)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                            if (DateTime.tryParse(p.meta.str('trashedAt') ?? '') case final t?)
                              Text(tr(context, 'Deleted ${fmtDate(context, t.toLocal())}', 'Eliminada ${fmtDate(context, t.toLocal())}'), style: theme.textTheme.bodySmall),
                          ]),
                        ),
                        PrismIconButton(icon: PhosphorIcons.arrowCounterClockwise(), tooltip: tr(context, 'Restore', 'Restaurar'), onPressed: () async {
                          await a.restorePoll(p);
                          if (context.mounted) PrismToast.success(context, message: tr(context, 'Restored', 'Restaurada'));
                        }),
                        PrismIconButton(icon: PhosphorIcons.trash(), tooltip: tr(context, 'Delete forever', 'Eliminar para siempre'), onPressed: () async {
                          if (await PrismDialog.confirm(context: context, title: tr(context, 'Delete forever?', '¿Eliminar para siempre?'), confirmLabel: tr(context, 'Delete', 'Eliminar'), destructive: true)) await a.purgePoll(p);
                        }),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ─────────────────────────────── Decisions ──────────────────────────────────

class PollDecisionsPage extends ConsumerWidget {
  const PollDecisionsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final polls = ref.watch(pollViewsProvider).where((p) => p.meta.decision != null).toList();
    final now = DateTime.now();
    final due = [
      for (final p in polls)
        if (DateTime.tryParse(p.meta.str('reviewAt') ?? '') case final r? when !r.isAfter(now) && p.meta.decision != DecisionStatus.archived) p,
    ];
    final byStatus = <String, List<PollView>>{};
    for (final p in polls) {
      (byStatus[p.meta.decision!] ??= []).add(p);
    }
    return _Page(
      title: tr(context, 'Decisions', 'Decisiones'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, NavBarInset.of(context) + 24),
        children: [
          if (polls.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(tr(context, 'Track what a poll decided from its Overview tab — accepted, rejected, postponed, implemented…', 'Registra lo que decidió una encuesta desde su pestaña Resumen: aceptada, rechazada, aplazada, aplicada…'), textAlign: TextAlign.center),
            ),
          if (due.isNotEmpty) ...[
            PollSectionTitle(tr(context, 'Review due', 'Revisión pendiente'), icon: PhosphorIcons.alarm()),
            for (final p in due) Padding(padding: const EdgeInsets.only(bottom: 8), child: PollCard(pollId: p.id, layout: PollLayout.compact)),
          ],
          for (final st in DecisionStatus.all)
            if (byStatus[st] != null) ...[
              PollSectionTitle(tr(context, DecisionStatus.label(st).$1, DecisionStatus.label(st).$2), icon: PhosphorIcons.gavel(), trailing: Text('${byStatus[st]!.length}')),
              for (final p in byStatus[st]!) Padding(padding: const EdgeInsets.only(bottom: 8), child: PollCard(pollId: p.id, layout: PollLayout.compact)),
            ],
        ],
      ),
    );
  }
}

// ─────────────────────────────── Filters ────────────────────────────────────

/// The full filter sheet. Returns the new filter, or null if dismissed.
Future<PollFilter?> showPollFilterSheet(BuildContext context, WidgetRef ref, PollFilter current) async {
  var f = PollFilter(current.m);
  PollFilter? out;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Filter polls', 'Filtrar encuestas'),
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final cats = ref.read(pollCategoryListProvider);
      final cols = ref.read(pollCollectionsProvider);
      final members = ref.read(pollMembersProvider);
      final theme = Theme.of(ctx);
      Widget title(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 6), child: Text(t, style: theme.textTheme.labelLarge));
      Widget multi(String key, Set<String> cur, List<(String, String, Widget?)> items) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (id, label, avatar) in items)
          PrismChip(
            label: label,
            avatar: avatar,
            selected: cur.contains(id),
            onTap: () => set(() => f = f.copyWith(key, (cur.contains(id) ? ({...cur}..remove(id)) : {...cur, id}).toList())),
          ),
      ]);
      Widget toggle(String key, bool v, String label, IconData icon) => PrismChip(label: label, avatar: Icon(icon, size: 14), selected: v, onTap: () => set(() => f = f.copyWith(key, v ? null : true)));
      Future<void> range(String fromKey, String toKey) async {
        final a = await showPrismDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
        if (a == null || !ctx.mounted) return;
        final b = await showPrismDatePicker(context: ctx, initialDate: a, firstDate: a, lastDate: DateTime(2100));
        set(() => f = f.copyWith(fromKey, a.toIso8601String()).copyWith(toKey, (b ?? a).toIso8601String()));
      }

      String rangeLabel(DateTime? a, DateTime? b, String fallback) => a == null ? fallback : '${fmtShortDay(ctx, a)} – ${fmtShortDay(ctx, b ?? a)}';
      return Flexible(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                title(tr(ctx, 'Status', 'Estado')),
                multi('status', f.statuses, [
                  ('active', tr(ctx, 'Active', 'Activa'), null),
                  ('scheduled', tr(ctx, 'Scheduled', 'Programada'), null),
                  ('closed', tr(ctx, 'Closed', 'Cerrada'), null),
                  ('expired', tr(ctx, 'Expired', 'Expirada'), null),
                  ('archived', tr(ctx, 'Archived', 'Archivada'), null),
                ]),
                title(tr(ctx, 'My participation', 'Mi participación')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (v, en, es) in [(null, 'Any', 'Cualquiera'), ('voted', 'Voted', 'He votado'), ('notVoted', 'Not voted', 'Sin votar')])
                    PrismChip(label: tr(ctx, en, es), selected: f.participation == v, onTap: () => set(() => f = f.copyWith('part', v))),
                ]),
                title(tr(ctx, 'More', 'Más')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  toggle('anon', f.anonymous, tr(ctx, 'Anonymous', 'Anónimas'), PhosphorIcons.eyeSlash()),
                  toggle('saved', f.saved, tr(ctx, 'Saved', 'Guardadas'), PhosphorIcons.bookmarkSimple()),
                  toggle('pinned', f.pinned, tr(ctx, 'Pinned', 'Fijadas'), PhosphorIcons.pushPin()),
                  toggle('scheduled', f.scheduled, tr(ctx, 'Scheduled', 'Programadas'), PhosphorIcons.calendarPlus()),
                  toggle('recurring', f.recurring, tr(ctx, 'Repeating', 'Repetidas'), PhosphorIcons.repeat()),
                ]),
                title(tr(ctx, 'Type', 'Tipo')),
                multi('types', f.types, [for (final t in PollFormats.list) (t.id, tr(ctx, t.en, t.es), Icon(pollFormatIcon(t.id), size: 14))]),
                title(tr(ctx, 'Category', 'Categoría')),
                multi('cats', f.categories, [for (final c in cats) (c.id, categoryName(ctx, c), c.emoji != null ? Text(c.emoji!) : Icon(c.icon ?? PhosphorIcons.tag(), size: 14))]),
                if (cols.isNotEmpty) ...[title(tr(ctx, 'Collection', 'Colección')), multi('cols', f.collections, [for (final c in cols) (c.id, collectionPath(cols, c), null)])],
                if (members.isNotEmpty) ...[title(tr(ctx, 'Created by', 'Creada por')), MemberDropdown.multi(selected: f.creators.toSet(), onChanged: (v) => set(() => f = f.copyWith('creators', v.toList())), members: members, noneLabel: tr(ctx, 'Anyone', 'Cualquiera'))],
                title(tr(ctx, 'Decision', 'Decisión')),
                multi('decisions', f.decisions, [for (final d in DecisionStatus.all) (d, tr(ctx, DecisionStatus.label(d).$1, DecisionStatus.label(d).$2), null)]),
                title(tr(ctx, 'Dates', 'Fechas')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  PrismChip(
                    label: rangeLabel(f.createdFrom, f.createdTo, tr(ctx, 'Created between…', 'Creada entre…')),
                    avatar: Icon(PhosphorIcons.calendarBlank(), size: 14),
                    selected: f.createdFrom != null,
                    onTap: () => f.createdFrom != null ? set(() => f = f.copyWith('cFrom', null).copyWith('cTo', null)) : range('cFrom', 'cTo'),
                  ),
                  PrismChip(
                    label: rangeLabel(f.closesFrom, f.closesTo, tr(ctx, 'Closes between…', 'Cierra entre…')),
                    avatar: Icon(PhosphorIcons.calendarX(), size: 14),
                    selected: f.closesFrom != null,
                    onTap: () => f.closesFrom != null ? set(() => f = f.copyWith('xFrom', null).copyWith('xTo', null)) : range('xFrom', 'xTo'),
                  ),
                ]),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(children: [
              PrismButton(label: tr(ctx, 'Clear', 'Limpiar'), onPressed: () => set(() => f = PollFilter({'q': current.query}))),
              const SizedBox(width: 6),
              PrismButton(
                label: tr(ctx, 'Save filter', 'Guardar filtro'),
                icon: PhosphorIcons.floppyDisk(),
                onPressed: () async {
                  final name = await askPollText(ctx, tr(ctx, 'Name this filter', 'Nombre del filtro'));
                  if (name == null || name.isEmpty) return;
                  final s = ref.read(pollSettingsProvider);
                  await ref.read(pollActionsProvider).saveSettings({
                    'filters': [
                      for (final x in s.savedFilters) if (x['name'] != name) x,
                      {...f.m, 'name': name}..removeWhere((k, v) => v == null || v == false || (v is List && v.isEmpty)),
                    ],
                  });
                  if (ctx.mounted) PrismToast.success(ctx, message: tr(ctx, 'Filter saved — find it under search', 'Filtro guardado: está en la búsqueda'));
                },
              ),
              const Spacer(),
              PrismButton(label: tr(ctx, 'Apply', 'Aplicar'), tone: PrismButtonTone.filled, onPressed: () {
                out = f;
                Navigator.of(ctx).pop();
              }),
            ]),
          ),
        ]),
      );
    }),
  );
  return out;
}

// ─────────────────────────────── Activity ───────────────────────────────────

/// What needs attention: votes waiting, closing soon, results, mentions.
Future<void> showPollActivity(BuildContext context, WidgetRef ref) {
  return PrismSheet.show(
    context: context,
    title: tr(context, 'Poll activity', 'Actividad'),
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final now = DateTime.now();
      final me = ref.watch(pollIdentityProvider);
      final s = ref.watch(pollSettingsProvider);
      final audience = ref.watch(audienceContextProvider);
      final polls = ref.watch(pollViewsProvider).where((p) => !p.meta.archived).toList();
      final waiting = [for (final p in polls) if (p.isOpen(now) && canVote(p, audience, me) && !memberHasVoted(p, me)) p];
      final soon = [
        for (final p in polls)
          if (p.isOpen(now) && p.closesAt != null && p.closesAt!.difference(now) <= Duration(hours: s.closingSoonHours)) p,
      ];
      final weekAgo = now.subtract(const Duration(days: 7));
      final results = [
        for (final p in polls)
          if (p.finishedAt(now) case final t? when t.isAfter(weekAgo)) p,
      ];
      final myComments = {for (final c in ref.watch(pollCommentsProvider)) if (c.memberId == me && me != null) c.id};
      final mentions = [
        for (final c in ref.watch(pollCommentsProvider))
          if (me != null && c.createdAt.isAfter(weekAgo) && c.memberId != me && (c.strings('mentions').contains(me) || myComments.contains(c.str('replyTo')))) c,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final byId = {for (final p in polls) p.id: p};
      final theme = Theme.of(ctx);
      Widget row(IconData icon, String title, String sub, VoidCallback onTap) => PrismListRow(leading: Icon(icon), title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text(sub), onTap: () {
        Navigator.of(ctx).pop();
        onTap();
      });
      return Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
          if (waiting.isEmpty && soon.isEmpty && results.isEmpty && mentions.isEmpty)
            Padding(padding: const EdgeInsets.all(16), child: Text(tr(ctx, 'Nothing new. You’re all caught up.', 'Nada nuevo. Todo al día.'))),
          if (waiting.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 4), child: Text(tr(ctx, 'Waiting for your vote', 'Esperan tu voto'), style: theme.textTheme.labelLarge)),
            for (final p in waiting) row(PhosphorIcons.checkSquare(), p.title, p.closesAt == null ? tr(ctx, 'No end date', 'Sin cierre') : countdown(ctx, p.closesAt!.difference(now)), () => context.push(AppRoutePaths.poll(p.id))),
          ],
          if (soon.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 4), child: Text(tr(ctx, 'Closing soon', 'Cierran pronto'), style: theme.textTheme.labelLarge)),
            for (final p in soon) row(PhosphorIcons.timer(), p.title, fmtDayTime(ctx, p.closesAt!), () => context.push(AppRoutePaths.poll(p.id))),
          ],
          if (results.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 4), child: Text(tr(ctx, 'Results this week', 'Resultados de esta semana'), style: theme.textTheme.labelLarge)),
            for (final p in results) row(PhosphorIcons.chartBar(), p.title, tr(ctx, '${p.voters.length} voted', '${p.voters.length} votaron'), () => context.push('${AppRoutePaths.poll(p.id)}?tab=results')),
          ],
          if (mentions.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 4), child: Text(tr(ctx, 'Mentions and replies', 'Menciones y respuestas'), style: theme.textTheme.labelLarge)),
            for (final c in mentions.take(20))
              if (byId[c.parentId] case final p?)
                row(PhosphorIcons.at(), p.title, c.title.replaceAll(RegExp(r'@\[[^\]]+\]'), '@…'), () => context.push('${AppRoutePaths.poll(p.id)}?tab=discussion')),
          ],
          const SizedBox(height: 8),
          row(PhosphorIcons.gear(), tr(ctx, 'Notification settings', 'Ajustes de avisos'), tr(ctx, 'Choose what Polls tells you about', 'Elige de qué te avisa'), () => context.push(AppRoutePaths.settingsFeaturesPolls)),
        ]),
      );
    }),
  );
}

// ─────────────────────────────── Export ─────────────────────────────────────

/// JSON for one or all polls. Anonymous voters are never identified.
Map<String, Object?> pollExportJson(PollView p, String Function(String) memberName) {
  String? who(String key) => p.isAnonymous || isHashedVoter(key) ? null : memberName(key);
  return {
    'id': p.id,
    'question': p.title,
    'description': p.description,
    'type': p.format,
    'anonymous': p.isAnonymous,
    'createdAt': p.poll.createdAt.toIso8601String(),
    'closesAt': p.closesAt?.toIso8601String(),
    'opensAt': p.opensAt?.toIso8601String(),
    'closed': p.poll.isClosed,
    'category': p.meta.category,
    'tags': p.meta.tags,
    'decision': p.meta.decision,
    'options': [
      for (final o in p.options)
        {
          'id': o.id,
          'text': o.text,
          'other': o.isOtherOption,
          'votes': [
            for (final v in o.votes)
              {
                'voter': who(v.memberId) ?? (p.isAnonymous || isHashedVoter(v.memberId) ? 'anonymous' : v.memberId),
                'response': voteBody(v.responseText),
                if (!p.isAnonymous && !isHashedVoter(v.memberId) && voteReason(v.responseText) != null) 'reason': voteReason(v.responseText),
                'at': p.isAnonymous ? null : v.votedAt.toIso8601String(),
              },
          ],
        },
    ],
  };
}

Future<void> _shareFile(BuildContext context, String name, String text) async {
  try {
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    await f.writeAsString(text);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: name));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
  }
}

String _csvCell(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// Export menu for a list of polls (all when [only] is null).
Future<void> showPollExport(BuildContext context, WidgetRef ref, {List<PollView>? only}) {
  final List<PollView> polls = only ?? ref.read(pollViewsProvider);
  final names = ref.read(pollNamesProvider);
  String name(String id) => names[id] ?? id;
  return showPollActionSheet(context, title: tr(context, 'Export ${polls.length} polls', 'Exportar ${polls.length} encuestas'), actions: [
    PollAction(PhosphorIcons.bracketsCurly(), tr(context, 'JSON (full data)', 'JSON (datos completos)'), () async {
      final text = const JsonEncoder.withIndent('  ').convert({'version': 1, 'polls': [for (final pv in polls) pollExportJson(pv, name)]});
      await _shareFile(context, 'prism-polls.json', text);
    }, subtitle: tr(context, 'Anonymous voters stay anonymous.', 'Los votos anónimos siguen anónimos.')),
    PollAction(PhosphorIcons.table(), tr(context, 'CSV (spreadsheet)', 'CSV (hoja de cálculo)'), () async {
      final rows = <List<Object?>>[
        ['poll', 'type', 'option', 'voter', 'response', 'voted_at'],
        for (final pv in polls)
          for (final o in pv.options)
            for (final v in o.votes)
              [
                pv.title,
                pv.format,
                o.text,
                pv.isAnonymous || isHashedVoter(v.memberId) ? 'anonymous' : name(v.memberId),
                voteBody(v.responseText),
                pv.isAnonymous ? '' : v.votedAt.toIso8601String(),
              ],
      ];
      await _shareFile(context, 'prism-polls.csv', rows.map((r) => r.map(_csvCell).join(',')).join('\n'));
    }),
    PollAction(PhosphorIcons.filePdf(), tr(context, 'Printable summary (PDF)', 'Resumen imprimible (PDF)'), () async {
      final bytes = await pollsPdf(context, polls);
      final ok = await savePdfBytes(ref, bytes, 'prism-polls.pdf');
      if (context.mounted) ok ? PrismToast.success(context, message: tr(context, 'PDF saved', 'PDF guardado')) : PrismToast.error(context, message: tr(context, 'Couldn’t save the PDF', 'No se pudo guardar el PDF'));
    }),
  ]);
}

/// A plain printable results summary.
Future<Uint8List> pollsPdf(BuildContext context, List<PollView> polls) async {
  final doc = pw.Document();
  final now = DateTime.now();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    build: (_) => [
      pw.Header(level: 0, child: pw.Text(tr(context, 'Polls summary', 'Resumen de encuestas'))),
      for (final pv in polls) ...[
        pw.Header(level: 1, child: pw.Text(pv.title)),
        pw.Text('${tr(context, pv.spec.en, pv.spec.es)} · ${tr(context, '${pv.voters.length} voted', '${pv.voters.length} votaron')}${pv.isAnonymous ? ' · ${tr(context, 'anonymous', 'anónima')}' : ''}'),
        if ((pv.description ?? '').isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.Text(pv.description!)),
        pw.SizedBox(height: 6),
        if (pv.spec.engine == PollEngine.single)
          for (final a in writtenAnswers(pv).take(50)) pw.Bullet(text: answerText(a))
        else if (!pv.isFinished(now) && pv.meta.results == ResultsVisibility.afterClose)
          pw.Text(tr(context, 'Results hidden until the poll closes.', 'Resultados ocultos hasta el cierre.'))
        else ...[
          for (final t in computeOutcome(pv).tallies)
            pw.Bullet(text: '${t.option.text}: ${pv.spec.engine == PollEngine.choice ? '${t.voters}' : t.score.toStringAsFixed(1)}'),
        ],
        pw.SizedBox(height: 10),
      ],
    ],
  ));
  return doc.save();
}
