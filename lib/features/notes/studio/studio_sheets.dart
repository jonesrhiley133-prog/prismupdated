/// Sheets shared by the Notes editor and workspace: headmate and note
/// pickers, note type, notebook, tags, authors and visibility, reminders,
/// appearance and the template gallery.
library;

import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/hub/notes_templates.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/notes/studio/studio_widgets.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/fonts/font_browser.dart';
import 'package:prism_plurality/shared/fonts/prism_fonts.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';

// ─────────────────────────────── Small rows ───────────────────────────────

/// A plain tappable row used in sheets (no stock ListTile).
class StudioRow extends StatelessWidget {
  const StudioRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.selected = false, this.dense = false});
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: selected ? cs.primary.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 7 : 11),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: selected ? FontWeight.w600 : null), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 3, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (trailing == null && selected) Icon(PhosphorIcons.check(), size: 18, color: cs.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

class StudioLabel extends StatelessWidget {
  const StudioLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
  );
}

// ─────────────────────────────── Members ───────────────────────────────

/// Picks one headmate. Returns their id, `''` for "nobody" when
/// [allowNone], or null when dismissed.
Future<String?> pickMember(BuildContext context, WidgetRef ref, {required String title, bool allowNone = false, String? current}) {
  final members = ref.read(userVisibleMemberListProvider).value ?? const <Member>[];
  final fronter = ref.read(primaryFronterIdProvider);
  return PrismSheet.show<String>(
    context: context,
    title: title,
    builder: (ctx) => _MemberList(members: members, fronter: fronter, current: current, allowNone: allowNone),
  );
}

class _MemberList extends StatefulWidget {
  const _MemberList({required this.members, required this.fronter, required this.current, required this.allowNone});
  final List<Member> members;
  final String? fronter;
  final String? current;
  final bool allowNone;

  @override
  State<_MemberList> createState() => _MemberListState();
}

class _MemberListState extends State<_MemberList> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final list = [...widget.members.where((m) => q.isEmpty || m.name.toLowerCase().contains(q))]
      ..sort((a, b) => (b.id == widget.fronter ? 1 : 0) - (a.id == widget.fronter ? 1 : 0));
    return Flexible(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (widget.members.length > 8)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: PrismTextField(controller: _q, hintText: tr(context, 'Search headmates', 'Buscar headmates'), onChanged: (_) => setState(() {})),
          ),
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
            if (widget.allowNone)
              StudioRow(
                title: tr(context, 'Nobody in particular', 'Nadie en concreto'),
                leading: const MemberDot(null),
                selected: widget.current == null,
                onTap: () => Navigator.pop(context, ''),
              ),
            for (final m in list)
              StudioRow(
                title: m.name,
                subtitle: m.id == widget.fronter ? tr(context, 'Fronting now', 'Al frente ahora') : null,
                leading: MemberDot(m),
                selected: widget.current == m.id,
                onTap: () => Navigator.pop(context, m.id),
              ),
            if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr(context, 'No headmates found.', 'No se encontraron headmates.'))),
          ]),
        ),
      ]),
    );
  }
}

/// Picks several headmates.
Future<List<String>?> pickMembers(BuildContext context, WidgetRef ref, {required String title, List<String> initial = const []}) {
  final members = ref.read(userVisibleMemberListProvider).value ?? const <Member>[];
  final sel = {...initial};
  return PrismSheet.show<List<String>>(
    context: context,
    title: title,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Flexible(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              for (final m in members)
                StudioRow(
                  title: m.name,
                  leading: MemberDot(m),
                  selected: sel.contains(m.id),
                  onTap: () => set(() => sel.contains(m.id) ? sel.remove(m.id) : sel.add(m.id)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              PrismButton(label: tr(ctx, 'Clear', 'Borrar'), onPressed: () => set(sel.clear)),
              const Spacer(),
              PrismButton(label: tr(ctx, 'Done', 'Hecho'), tone: PrismButtonTone.filled, onPressed: () => Navigator.pop(ctx, sel.toList())),
            ]),
          ),
        ]),
      ),
    ),
  );
}

// ─────────────────────────────── Notes ───────────────────────────────

/// Picks a note (for links, moving blocks, merging).
Future<NoteView?> pickNote(BuildContext context, WidgetRef ref, {required String title, String? excludeId}) {
  final all = ref.read(noteViewsProvider).where((v) => !v.inTrash && v.id != excludeId).toList()..sort((a, b) => b.updated.compareTo(a.updated));
  return PrismSheet.showFullScreen<NoteView>(
    context: context,
    builder: (ctx, scroll) => _NotePickerBody(all: all, title: title, scroll: scroll),
  );
}

class _NotePickerBody extends StatefulWidget {
  const _NotePickerBody({required this.all, required this.title, required this.scroll});
  final List<NoteView> all;
  final String title;
  final ScrollController scroll;

  @override
  State<_NotePickerBody> createState() => _NotePickerBodyState();
}

class _NotePickerBodyState extends State<_NotePickerBody> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final list = q.isEmpty ? widget.all : (widget.all.where((v) => searchScore(v, q) > 0).toList()..sort((a, b) => searchScore(b, q).compareTo(searchScore(a, q))));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(context)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: PrismTextField(controller: _q, autofocus: true, hintText: tr(context, 'Search notes', 'Buscar notas'), onChanged: (_) => setState(() {})),
      ),
      Expanded(
        child: list.isEmpty
            ? Center(child: Text(tr(context, 'No notes found.', 'No se encontraron notas.')))
            : ListView.builder(
                controller: widget.scroll,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final v = list[i];
                  return StudioRow(
                    title: v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title,
                    subtitle: v.isPrivate ? null : notePreview(v.note.body, max: 90),
                    leading: Icon(noteTypeIcon(v.type), size: 20),
                    onTap: () => Navigator.pop(context, v),
                  );
                },
              ),
      ),
    ]);
  }
}

/// Picks a note type for a new note. Returns the type id.
Future<String?> pickNoteType(BuildContext context, {String? current, bool Function(String id)? enabled, String? title}) => PrismSheet.show<String>(
  context: context,
  title: title ?? tr(context, 'Note type', 'Tipo de nota'),
  builder: (ctx) => Flexible(
    child: GridView.extent(
      shrinkWrap: true,
      maxCrossAxisExtent: 180,
      childAspectRatio: 2.6,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      children: [
        for (final t in noteTypes)
          Builder(builder: (ctx) {
            final ok = enabled?.call(t.id) ?? true;
            final cs = Theme.of(ctx).colorScheme;
            final sel = t.id == current;
            return Opacity(
              opacity: ok ? 1 : 0.4,
              child: Material(
                color: sel ? cs.primary.withValues(alpha: 0.12) : lookFillOf(context, cs.surfaceContainerHigh),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: ok ? () => Navigator.pop(ctx, t.id) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(children: [
                      Icon(noteTypeIcon(t.id), size: 18, color: sel ? cs.primary : cs.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(child: Text(isEs(ctx) ? t.es : t.en, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.bodyMedium)),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ],
    ),
  ),
);

/// Converts a note to another type (only types that fit its content).
Future<void> changeNoteType(BuildContext context, WidgetRef ref, NoteView v) async {
  final empty = v.note.body.trim().isEmpty;
  final to = await pickNoteType(
    context,
    current: v.type,
    title: tr(context, 'Convert to…', 'Convertir en…'),
    enabled: (id) => canConvertType(v.type, id, bodyEmpty: empty),
  );
  if (to == null || to == v.type || !context.mounted) return;
  var makeChecklist = false;
  final target = noteTypeOf(to);
  if (target.family == 'list' && !v.isChecklisty && !empty) {
    makeChecklist = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Turn lines into checkboxes?', '¿Convertir las líneas en casillas?'),
      message: tr(context, 'Each line of the note becomes a checklist item. A version is saved first.', 'Cada línea se convierte en un elemento de la lista. Antes se guarda una versión.'),
      confirmLabel: tr(context, 'Convert lines', 'Convertir líneas'),
      cancelLabel: tr(context, 'Keep text as is', 'Dejar el texto'),
    );
    if (makeChecklist) await ref.read(noteActionsProvider).snapshot(v.note, reason: 'convert');
  }
  await ref.read(studioActionsProvider).convertType(v, to, makeChecklist: makeChecklist);
}

/// Moves notes into a notebook (or out of all notebooks).
Future<void> moveNoteToNotebook(BuildContext context, WidgetRef ref, List<NoteView> notes) async {
  if (notes.isEmpty) return;
  final books = ref.read(orderedNotebooksProvider).where((b) => !b.archived).toList();
  final folders = ref.read(noteFoldersProvider).where((f) => !f.isSmart).toList();
  final current = notes.length == 1 ? notes.first : null;
  final picked = await PrismSheet.show<(String?, String?)>(
    context: context,
    title: notes.length == 1 ? tr(context, 'Move to notebook', 'Mover a cuaderno') : tr(context, 'Move ${notes.length} notes', 'Mover ${notes.length} notas'),
    builder: (ctx) => Flexible(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
        StudioRow(
          title: tr(ctx, 'No notebook', 'Sin cuaderno'),
          leading: Icon(PhosphorIcons.tray()),
          selected: current != null && current.notebook == null,
          onTap: () => Navigator.pop(ctx, (null, null)),
        ),
        for (final b in books) ...[
          StudioRow(
            title: b.name,
            leading: Icon(iconFor(b.icon, fallback: PhosphorIcons.notebook()), color: b.color == null ? null : Color(b.color!)),
            selected: current?.notebook == b.id && current?.folder == null,
            onTap: () => Navigator.pop(ctx, (b.id, null)),
          ),
          for (final f in folders.where((f) => f.notebook == b.id))
            Padding(
              padding: EdgeInsets.only(left: 24.0 + 16 * (folderPath(folders, f.id).length - 1)),
              child: StudioRow(
                dense: true,
                title: f.name,
                leading: Icon(PhosphorIcons.folder(), size: 18),
                selected: current?.folder == f.id,
                onTap: () => Navigator.pop(ctx, (b.id, f.id)),
              ),
            ),
        ],
        if (books.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(tr(ctx, 'No notebooks yet. Create one from the sidebar.', 'Aún no hay cuadernos. Crea uno desde la barra lateral.'))),
      ]),
    ),
  );
  if (picked == null) return;
  await ref.read(studioActionsProvider).bulkMeta(notes.map((n) => n.id), {NoteField.notebook: picked.$1, NoteField.folder: picked.$2, NoteX.inbox: null});
}

// ─────────────────────────────── Tags ───────────────────────────────

Future<void> editNoteTagsSheet(BuildContext context, WidgetRef ref, NoteView v) async {
  final result = await pickTags(context, ref, initial: v.tags, title: tr(context, 'Tags', 'Etiquetas'));
  if (result == null) return;
  await ref.read(noteActionsProvider).setMeta(v.id, {NoteField.tags: result.isEmpty ? null : result});
}

/// Picks tags (existing or new).
Future<List<String>?> pickTags(BuildContext context, WidgetRef ref, {List<String> initial = const [], required String title}) {
  final sel = [...initial];
  final input = TextEditingController();
  return PrismSheet.show<List<String>>(
    context: context,
    title: title,
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final all = ref.watch(noteTagsProvider);
      return StatefulBuilder(builder: (ctx, set) {
        void add(String raw) {
          final t = raw.trim().replaceFirst(RegExp('^#'), '').toLowerCase().replaceAll(RegExp(r'\s+'), '-');
          if (t.isEmpty) return;
          set(() {
            if (!sel.contains(t)) sel.add(t);
            input.clear();
          });
        }

        final q = input.text.trim().toLowerCase();
        final byCat = <String, List<NoteTagInfo>>{};
        for (final t in all.where((t) => q.isEmpty || t.name.contains(q))) {
          (byCat[t.category ?? ''] ??= []).add(t);
        }
        return Flexible(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: PrismTextField(controller: input, hintText: tr(ctx, 'Add or find a tag', 'Añade o busca una etiqueta'), onChanged: (_) => set(() {}), onSubmitted: add),
            ),
            if (sel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Wrap(spacing: 6, runSpacing: 6, children: [for (final t in sel) PrismChip(label: '#$t  ✕', selected: true, onTap: () => set(() => sel.remove(t)))]),
              ),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), children: [
                if (q.isNotEmpty && !all.any((t) => t.name == q)) StudioRow(title: tr(ctx, 'Create "#$q"', 'Crear "#$q"'), leading: Icon(PhosphorIcons.plus()), onTap: () => add(q)),
                for (final e in byCat.entries) ...[
                  if (e.key.isNotEmpty) StudioLabel(e.key),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in e.value)
                      PrismChip(
                        label: '#${t.name}',
                        selected: sel.contains(t.name),
                        tintColor: t.color == null ? null : Color(t.color!),
                        onTap: () => set(() => sel.contains(t.name) ? sel.remove(t.name) : sel.add(t.name)),
                      ),
                  ]),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Align(alignment: Alignment.centerRight, child: PrismButton(label: tr(ctx, 'Done', 'Hecho'), tone: PrismButtonTone.filled, onPressed: () => Navigator.pop(ctx, sel))),
            ),
          ]),
        );
      });
    }),
  ).whenComplete(input.dispose);
}

// ─────────────────────────── Authors & visibility ───────────────────────────

/// Authorship, co-authors, group, visibility and per-block authors.
Future<void> editNoteAuthorsSheet(BuildContext context, WidgetRef ref, NoteView v) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Authors & visibility', 'Autoría y visibilidad'),
  builder: (ctx) => Flexible(child: _AuthorsBody(noteId: v.id)),
);

class _AuthorsBody extends ConsumerWidget {
  const _AuthorsBody({required this.noteId});
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(noteViewsProvider.select((all) => all.where((x) => x.id == noteId).firstOrNull));
    if (v == null) return const SizedBox.shrink();
    final members = watchMembers(ref);
    final notes = ref.read(noteActionsProvider);
    final co = v.authors.where((a) => a != v.note.memberId).toList();
    final theme = Theme.of(context);
    final settings = ref.watch(studioSettingsProvider);
    return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(12, 0, 12, 20), children: [
      StudioLabel(tr(context, 'Author', 'Autor')),
      StudioRow(
        title: members[v.note.memberId]?.name ?? tr(context, 'Unassigned', 'Sin asignar'),
        subtitle: tr(context, 'Set by the writer. Prism never changes this on its own.', 'Lo elige quien escribe. Prism nunca lo cambia solo.'),
        leading: MemberDot(members[v.note.memberId]),
        trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
        onTap: () async {
          final id = await pickMember(context, ref, title: tr(context, 'Author', 'Autor'), allowNone: true, current: v.note.memberId);
          if (id == null) return;
          await ref.read(noteNotifierProvider.notifier).updateNote(v.note.copyWith(memberId: id.isEmpty ? null : id));
        },
      ),
      StudioLabel(tr(context, 'Also written by', 'También escrito por')),
      StudioRow(
        title: co.isEmpty ? tr(context, 'Nobody else', 'Nadie más') : co.map((a) => members[a]?.name ?? '?').join(', '),
        leading: co.isEmpty ? Icon(PhosphorIcons.usersThree()) : MemberStack([for (final a in co) members[a]]),
        trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
        onTap: () async {
          final ids = await pickMembers(context, ref, title: tr(context, 'Also written by', 'También escrito por'), initial: co);
          if (ids == null) return;
          await notes.setMeta(v.id, {NoteField.authors: ids.where((i) => i != v.note.memberId).toList()});
        },
      ),
      StudioLabel(tr(context, 'Visibility', 'Visibilidad')),
      PrismSwitchRow(
        title: tr(context, 'Shared with the system', 'Compartida con el sistema'),
        subtitle: tr(context, 'Off makes it a personal note for its author.', 'Desactivado la convierte en nota personal de su autor.'),
        value: v.shared,
        onChanged: (on) => notes.setMeta(v.id, {NoteField.shared: on, NoteField.personalFor: on ? null : v.note.memberId}),
      ),
      PrismSwitchRow(
        title: tr(context, 'Hide from previews', 'Ocultar en vistas previas'),
        subtitle: tr(
          context,
          'Keeps the text out of note previews, Home widgets, search snippets and notifications. This is about where it shows up. It does not encrypt the note.',
          'Mantiene el texto fuera de las vistas previas, widgets de Inicio, fragmentos de búsqueda y notificaciones. Afecta a dónde aparece. No cifra la nota.',
        ),
        value: v.isPrivate,
        onChanged: (on) => notes.setMeta(v.id, {NoteX.hidden: on ? true : null}),
      ),
      StudioLabel(tr(context, 'Group', 'Grupo')),
      StudioRow(
        title: v.group ?? tr(context, 'No group', 'Sin grupo'),
        leading: Icon(PhosphorIcons.usersFour()),
        trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
        onTap: () async {
          final g = await askText(context, title: tr(context, 'Group', 'Grupo'), initial: v.group ?? '', hint: tr(context, 'e.g. Littles, Protectors', 'p. ej. Peques, Protectores'));
          if (g == null) return;
          await notes.setMeta(v.id, {NoteX.group: g.trim().isEmpty ? null : g.trim()});
        },
      ),
      PrismSwitchRow(
        title: tr(context, 'Show who wrote each block', 'Mostrar quién escribió cada bloque'),
        subtitle: tr(context, 'A coloured mark beside each paragraph for whoever was writing.', 'Una marca de color junto a cada párrafo según quién escribía.'),
        value: v.blockAuthors ?? settings.blockAuthorsDefault,
        onChanged: (on) => notes.setMeta(v.id, {NoteX.blockAuthors: on}),
      ),
      if (v.contributions.isNotEmpty) ...[
        StudioLabel(tr(context, 'Contributor history', 'Historial de colaboradores')),
        for (final (m, at) in v.contributions.reversed.take(12))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              MemberDot(members[m], size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(members[m]?.name ?? tr(context, 'Unknown', 'Desconocido'), style: theme.textTheme.bodyMedium)),
              Text(relTime(context, at), style: theme.textTheme.bodySmall),
            ]),
          ),
      ],
    ]);
  }
}

// ─────────────────────────────── Reminders ───────────────────────────────

/// Sets or clears the note's reminder. Nothing is scheduled until the
/// writer presses Save.
Future<void> editNoteReminderSheet(BuildContext context, WidgetRef ref, NoteView v) async {
  final now = DateTime.now();
  var when = v.reminder ?? DateTime(now.year, now.month, now.day, now.hour + 1);
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Reminder', 'Recordatorio'),
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final loc = ctx.dateLocale;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr(ctx, 'Prism will notify you about this note. Hidden notes show only "Note reminder".', 'Prism te avisará de esta nota. Las notas ocultas solo muestran "Recordatorio de nota".'), style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (label, d) in [
              (tr(ctx, 'In 1 hour', 'En 1 hora'), now.add(const Duration(hours: 1))),
              (tr(ctx, 'This evening', 'Esta tarde'), DateTime(now.year, now.month, now.day, 19)),
              (tr(ctx, 'Tomorrow morning', 'Mañana por la mañana'), DateTime(now.year, now.month, now.day + 1, 9)),
              (tr(ctx, 'Next week', 'La próxima semana'), DateTime(now.year, now.month, now.day + 7, 9)),
            ])
              PrismChip(label: label, selected: false, onTap: () => set(() => when = d)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: PrismButton(
                icon: PhosphorIcons.calendarBlank(),
                label: DateFormat.yMMMEd(loc).format(when),
                onPressed: () async {
                  final d = await showPrismDatePicker(context: ctx, initialDate: when, firstDate: DateTime(now.year - 1));
                  if (d != null) set(() => when = DateTime(d.year, d.month, d.day, when.hour, when.minute));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismButton(
                icon: PhosphorIcons.clock(),
                label: DateFormat.jm(loc).format(when),
                onPressed: () async {
                  final t = await showPrismTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(when));
                  if (t != null) set(() => when = DateTime(when.year, when.month, when.day, t.hour, t.minute));
                },
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            if (v.reminder != null)
              PrismButton(
                label: tr(ctx, 'Remove reminder', 'Quitar recordatorio'),
                onPressed: () async {
                  await ref.read(noteActionsProvider).setMeta(v.id, {NoteField.reminder: null, NoteField.reminderDone: null});
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            const Spacer(),
            PrismButton(
              label: tr(ctx, 'Save reminder', 'Guardar recordatorio'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                await ref.read(noteActionsProvider).setMeta(v.id, {NoteField.reminder: when.toIso8601String(), NoteField.reminderDone: null});
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ]),
        ]),
      );
    }),
  );
}

// ─────────────────────────────── Appearance ───────────────────────────────

/// Paper, fonts, spacing, width, headings, accent, cover and icon.
Future<void> editNoteAppearance(BuildContext context, WidgetRef ref, NoteView v) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _AppearanceBody(noteId: v.id, scroll: scroll),
);

class _AppearanceBody extends ConsumerWidget {
  const _AppearanceBody({required this.noteId, required this.scroll});
  final String noteId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(noteViewsProvider.select((all) => all.where((x) => x.id == noteId).firstOrNull));
    if (v == null) return const SizedBox.shrink();
    final s = v.style;
    final studio = ref.read(studioActionsProvider);
    final notes = ref.read(noteActionsProvider);
    final theme = Theme.of(context);
    void set(Map<String, Object?> change) => studio.setStyle(v.id, NoteStyle.fromJson({...s.toJson(), ...change}..removeWhere((_, x) => x == null)));
    Widget slider(String label, double value, double min, double max, String key, {int? divisions, String Function(double)? fmt}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, top: 6),
        child: Row(children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(fmt?.call(value) ?? value.toStringAsFixed(0), style: theme.textTheme.bodySmall),
        ]),
      ),
      Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, label: fmt?.call(value) ?? value.toStringAsFixed(0), onChanged: (x) => set({key: x})),
    ]);
    Widget choices(List<(String, String)> items, String value, void Function(String) onTap) => Wrap(spacing: 6, runSpacing: 6, children: [
      for (final (id, label) in items) PrismChip(label: label, selected: value == id, onTap: () => onTap(id)),
    ]);
    final colors = paperColorsFor(context, s, noteColor: v.color);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(context, 'Page appearance', 'Aspecto de la página'), style: theme.textTheme.titleMedium)),
          if (!s.isDefault || v.paper != NotePaper.plain)
            PrismButton(
              label: tr(context, 'Reset', 'Restablecer'),
              density: PrismControlDensity.compact,
              onPressed: () async {
                await studio.setStyle(v.id, const NoteStyle());
                await notes.setMeta(v.id, {NoteField.paper: null});
              },
            ),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(context)),
        ]),
      ),
      // Live preview.
      Container(
        height: 90,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: colors.paper, borderRadius: BorderRadius.circular(10), border: Border.all(color: theme.colorScheme.outlineVariant)),
        child: CustomPaint(
          painter: PaperPainter(pattern: v.paper, texture: s.texture, line: colors.line, step: s.size * s.lineHeight),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              tr(context, 'The quick brown fox writes a note.', 'El veloz zorro escribe una nota.'),
              style: noteFontStyle(s.font, TextStyle(fontSize: s.size, height: s.lineHeight, color: colors.ink)),
            ),
          ),
        ),
      ),
      Expanded(
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
          StudioLabel(tr(context, 'Paper', 'Papel')),
          choices([
            (NotePaper.plain, tr(context, 'Blank', 'En blanco')),
            (NotePaper.lined, tr(context, 'Lined', 'Rayado')),
            (NotePaper.dots, tr(context, 'Dotted', 'Punteado')),
            (NotePaper.graph, tr(context, 'Graph', 'Milimetrado')),
            (NotePaper.grid, tr(context, 'Grid', 'Cuadrícula')),
          ], v.paper, (p) => notes.setMeta(v.id, {NoteField.paper: p == NotePaper.plain ? null : p})),
          StudioLabel(tr(context, 'Paper colour', 'Color del papel')),
          choices([
            (PaperTone.theme, tr(context, 'Theme', 'Tema')),
            (PaperTone.white, tr(context, 'White', 'Blanco')),
            (PaperTone.cream, tr(context, 'Cream', 'Crema')),
            (PaperTone.dark, tr(context, 'Dark', 'Oscuro')),
            (PaperTone.pastel, tr(context, 'Pastel', 'Pastel')),
            (PaperTone.custom, tr(context, 'Custom', 'Personalizado')),
          ], s.tone, (t) => set({'tone': t})),
          if (s.tone == PaperTone.custom || s.tone == PaperTone.pastel)
            Padding(padding: const EdgeInsets.only(top: 8), child: ColorChoiceRow(value: s.paperColor, onChanged: (c) => set({'paperColor': c}))),
          StudioLabel(tr(context, 'Texture', 'Textura')),
          choices([
            ('none', tr(context, 'None', 'Ninguna')),
            ('paper', tr(context, 'Paper', 'Papel')),
            ('linen', tr(context, 'Linen', 'Lino')),
            ('canvas', tr(context, 'Canvas', 'Lienzo')),
          ], s.texture, (t) => set({'texture': t == 'none' ? null : t})),
          StudioLabel(tr(context, 'Accent', 'Acento')),
          Row(children: [
            Expanded(child: ColorChoiceRow(value: s.accent, onChanged: (c) => set({'accent': c}))),
            if (s.accent != null) PrismIconButton(icon: PhosphorIcons.arrowCounterClockwise(), tooltip: tr(context, 'Use theme accent', 'Usar acento del tema'), onPressed: () => set({'accent': null})),
          ]),
          StudioLabel(tr(context, 'Text', 'Texto')),
          StudioRow(
            title: tr(context, 'Font', 'Fuente'),
            subtitle: s.font == null ? tr(context, 'App font', 'Fuente de la app') : PrismFonts.isCatalog(s.font) ? PrismFonts.familyOf(s.font!) : tr(context, 'Imported font', 'Fuente importada'),
            leading: Icon(PhosphorIcons.textAa()),
            trailing: s.font == null ? null : PrismIconButton(icon: PhosphorIcons.x(), size: 32, tooltip: tr(context, 'Use app font', 'Usar fuente de la app'), onPressed: () => set({'font': null})),
            onTap: () async {
              final f = await showPrismFontBrowser(context, current: s.font);
              if (f != null) set({'font': f.key});
            },
          ),
          slider(tr(context, 'Size', 'Tamaño'), s.size, 11, 30, 'size', divisions: 19),
          slider(tr(context, 'Line spacing', 'Interlineado'), s.lineHeight, 1, 2.4, 'line', divisions: 14, fmt: (x) => x.toStringAsFixed(1)),
          slider(tr(context, 'Paragraph spacing', 'Espacio entre párrafos'), s.paragraph, 0, 40, 'para', divisions: 20),
          slider(tr(context, 'Margins', 'Márgenes'), s.margin, 4, 96, 'margin', divisions: 23),
          StudioLabel(tr(context, 'Page width', 'Ancho de página')),
          choices([
            ('narrow', tr(context, 'Narrow', 'Estrecha')),
            ('standard', tr(context, 'Standard', 'Estándar')),
            ('wide', tr(context, 'Wide', 'Ancha')),
            ('full', tr(context, 'Full', 'Completa')),
          ], s.width, (w) => set({'width': w == 'standard' ? null : w})),
          StudioLabel(tr(context, 'Headings', 'Títulos')),
          choices([
            ('classic', tr(context, 'Classic', 'Clásico')),
            ('serif', tr(context, 'Serif', 'Serif')),
            ('accent', tr(context, 'Accent colour', 'Color de acento')),
            ('underlined', tr(context, 'Underlined', 'Subrayado')),
            ('caps', tr(context, 'Spaced', 'Espaciado')),
          ], s.headings, (h) => set({'headings': h == 'classic' ? null : h})),
          StudioLabel(tr(context, 'Cover, icon and background', 'Portada, icono y fondo')),
          StudioRow(
            title: v.cover == null ? tr(context, 'Add a cover', 'Añadir portada') : tr(context, 'Change cover', 'Cambiar portada'),
            leading: Icon(PhosphorIcons.image()),
            trailing: v.cover == null ? null : PrismIconButton(icon: PhosphorIcons.trash(), size: 32, tooltip: tr(context, 'Remove cover', 'Quitar portada'), onPressed: () => notes.setMeta(v.id, {NoteField.cover: null})),
            onTap: () async {
              final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.banner);
              if (id != null) await notes.setMeta(v.id, {NoteField.cover: id});
            },
          ),
          StudioRow(
            title: s.background == null ? tr(context, 'Page background image', 'Imagen de fondo') : tr(context, 'Change background image', 'Cambiar imagen de fondo'),
            subtitle: tr(context, 'Shown faintly behind the text.', 'Se muestra tenue detrás del texto.'),
            leading: Icon(PhosphorIcons.imageSquare()),
            trailing: s.background == null ? null : PrismIconButton(icon: PhosphorIcons.trash(), size: 32, tooltip: tr(context, 'Remove background', 'Quitar fondo'), onPressed: () => set({'bg': null})),
            onTap: () async {
              final id = await PrismMedia.pickImage(ref);
              if (id != null) set({'bg': id});
            },
          ),
          StudioLabel(tr(context, 'Icon', 'Icono')),
          IconChoiceGrid(value: v.icon, onChanged: (k) => notes.setMeta(v.id, {NoteField.icon: k == v.icon ? null : k})),
          StudioLabel(tr(context, 'Card colour in the library', 'Color de la tarjeta en la biblioteca')),
          Row(children: [
            Expanded(child: ColorChoiceRow(value: v.color, onChanged: (c) => notes.setMeta(v.id, {NoteField.color: c}))),
            if (v.color != null) PrismIconButton(icon: PhosphorIcons.arrowCounterClockwise(), tooltip: tr(context, 'No colour', 'Sin color'), onPressed: () => notes.setMeta(v.id, {NoteField.color: null})),
          ]),
        ]),
      ),
    ]);
  }
}

// ─────────────────────────────── Templates ───────────────────────────────

/// What a template gives the new note.
typedef TemplatePick = ({String title, String body, String type});

/// The template gallery: built-in and saved templates by category, with
/// a preview that can be edited before use.
Future<TemplatePick?> showTemplateGallery(BuildContext context, WidgetRef ref) => PrismSheet.showFullScreen<TemplatePick>(
  context: context,
  builder: (ctx, scroll) => _TemplateGallery(scroll: scroll),
);

class _Tpl {
  _Tpl({required this.id, required this.title, required this.body, required this.category, required this.icon, required this.type, this.description = '', this.record, this.collection});
  final String id;
  final String title;
  final String body;
  final String category;
  final String icon;
  final String type;
  final String description;
  final TrackerRecord? record;
  final String? collection;
}

class _TemplateGallery extends ConsumerStatefulWidget {
  const _TemplateGallery({required this.scroll});
  final ScrollController scroll;

  @override
  ConsumerState<_TemplateGallery> createState() => _TemplateGalleryState();
}

class _TemplateGalleryState extends ConsumerState<_TemplateGallery> {
  String _cat = '';
  final _q = TextEditingController();
  _Tpl? _open;
  final _editTitle = TextEditingController();
  final _editBody = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    _editTitle.dispose();
    _editBody.dispose();
    super.dispose();
  }

  List<_Tpl> _all() {
    final now = DateTime.now();
    return [
      for (final t in noteTemplates) _Tpl(id: t.id, title: t.title, body: t.fill(now), category: t.category, icon: t.icon, type: t.type, description: t.description),
      for (final r in ref.watch(customNoteTemplatesProvider))
        _Tpl(
          id: r.id,
          title: r.title,
          body: (r.body ?? '').replaceAll('{date}', DateFormat('yyyy-MM-dd').format(now)),
          category: NoteTemplateCategory.custom,
          icon: r.str('icon') ?? 'notepad',
          type: r.str(NoteX.type) ?? 'standard',
          record: r,
          collection: r.str(NoteX.templateCollection),
        ),
    ];
  }

  void _preview(_Tpl t) {
    _editTitle.text = t.title;
    _editBody.text = t.body;
    setState(() => _open = t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = isEs(context);
    final open = _open;
    if (open != null) return _previewView(context, open);
    final all = _all();
    final q = _q.text.trim().toLowerCase();
    final shown = all.where((t) => (_cat.isEmpty || t.category == _cat || (t.collection != null && 'col:${t.collection}' == _cat)) && (q.isEmpty || t.title.toLowerCase().contains(q) || t.description.toLowerCase().contains(q))).toList();
    final collections = {for (final t in all) if (t.collection != null) t.collection!}.toList()..sort();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(tr(context, 'Templates', 'Plantillas'), style: theme.textTheme.titleMedium)),
          PrismIconButton(icon: PhosphorIcons.x(), tooltip: tr(context, 'Close', 'Cerrar'), onPressed: () => Navigator.pop(context)),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: PrismTextField(controller: _q, hintText: tr(context, 'Search templates', 'Buscar plantillas'), onChanged: (_) => setState(() {}))),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          for (final (id, label) in [
            ('', tr(context, 'All', 'Todas')),
            for (final c in NoteTemplateCategory.all) (c, NoteTemplateCategory.label(c, es: es)),
            if (all.any((t) => t.record != null)) (NoteTemplateCategory.custom, NoteTemplateCategory.label(NoteTemplateCategory.custom, es: es)),
            for (final c in collections) ('col:$c', c),
          ])
            Padding(padding: const EdgeInsets.only(right: 6), child: PrismChip(label: label, selected: _cat == id, onTap: () => setState(() => _cat = id))),
        ]),
      ),
      Expanded(
        child: shown.isEmpty
            ? Center(child: Text(tr(context, 'No templates match.', 'Ninguna plantilla coincide.')))
            : GridView.builder(
                controller: widget.scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisExtent: 112, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final t = shown[i];
                  final cs = theme.colorScheme;
                  return Material(
                    color: lookFillOf(context, cs.surfaceContainerHigh),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _preview(t),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(iconFor(t.icon, fallback: noteTypeIcon(t.type)), size: 18, color: cs.primary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(t.title, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ]),
                          const SizedBox(height: 6),
                          Expanded(
                            child: Text(
                              t.description.isNotEmpty ? t.description : notePreview(t.body, max: 100),
                              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _previewView(BuildContext context, _Tpl t) {
    final theme = Theme.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
        child: Row(children: [
          PrismIconButton(icon: PhosphorIcons.arrowLeft(), tooltip: tr(context, 'Back to templates', 'Volver a plantillas'), onPressed: () => setState(() => _open = null)),
          Expanded(child: Text(tr(context, 'Preview and edit', 'Vista previa y edición'), style: theme.textTheme.titleMedium)),
          if (t.record != null)
            PrismPopupMenu<String>(
              icon: PhosphorIcons.dotsThreeVertical(),
              tooltip: tr(context, 'Template options', 'Opciones de plantilla'),
              items: [
                PrismMenuItem(value: 'save', label: tr(context, 'Save changes to template', 'Guardar cambios en la plantilla'), icon: PhosphorIcons.floppyDisk()),
                PrismMenuItem(value: 'collection', label: tr(context, 'Move to collection', 'Mover a colección'), icon: PhosphorIcons.folders()),
                PrismMenuItem(value: 'delete', label: tr(context, 'Delete template', 'Eliminar plantilla'), icon: PhosphorIcons.trash()),
              ],
              onSelected: (a) async {
                final studio = ref.read(studioActionsProvider);
                switch (a) {
                  case 'save':
                    await studio.saveTemplate(editing: t.record, title: _editTitle.text.trim(), body: _editBody.text, collection: t.collection ?? '', type: t.type, icon: t.icon);
                    if (context.mounted) PrismToast.success(context, message: tr(context, 'Template saved', 'Plantilla guardada'));
                  case 'collection':
                    final c = await askText(context, title: tr(context, 'Collection', 'Colección'), initial: t.collection ?? '', hint: tr(context, 'Leave empty for none', 'Déjalo vacío para ninguna'));
                    if (c == null) return;
                    await studio.saveTemplate(editing: t.record, title: t.title, body: t.record!.body ?? '', collection: c, type: t.type, icon: t.icon);
                    setState(() => _open = null);
                  case 'delete':
                    final ok = await PrismDialog.confirm(context: context, title: tr(context, 'Delete this template?', '¿Eliminar esta plantilla?'), message: tr(context, 'Notes made from it are not affected.', 'Las notas creadas con ella no cambian.'), destructive: true, confirmLabel: tr(context, 'Delete', 'Eliminar'), cancelLabel: tr(context, 'Cancel', 'Cancelar'));
                    if (!ok) return;
                    await studio.deleteTemplate(t.record!);
                    setState(() => _open = null);
                }
              },
            ),
        ]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          Text(tr(context, 'Changes here only affect the new note.', 'Los cambios aquí solo afectan a la nota nueva.'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          PrismTextField(controller: _editTitle, hintText: tr(context, 'Title', 'Título')),
          const SizedBox(height: 8),
          PrismTextField(controller: _editBody, maxLines: 22, minLines: 10),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(children: [
          Icon(noteTypeIcon(t.type), size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text(noteTypeName(context, t.type), style: theme.textTheme.bodySmall)),
          PrismButton(
            label: tr(context, 'Use template', 'Usar plantilla'),
            icon: PhosphorIcons.check(),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.pop<TemplatePick>(context, (title: _editTitle.text.trim(), body: _editBody.text, type: t.type)),
          ),
        ]),
      ),
    ]);
  }
}

/// Saves a note as a reusable template.
Future<void> saveNoteAsTemplate(BuildContext context, WidgetRef ref, NoteView v) async {
  final name = await askText(context, title: tr(context, 'Template name', 'Nombre de la plantilla'), initial: v.title, confirm: tr(context, 'Next', 'Siguiente'));
  if (name == null || name.trim().isEmpty || !context.mounted) return;
  final existing = {for (final r in ref.read(customNoteTemplatesProvider)) if (r.str(NoteX.templateCollection) != null) r.str(NoteX.templateCollection)!};
  final collection = await askText(
    context,
    title: tr(context, 'Collection (optional)', 'Colección (opcional)'),
    hint: existing.isEmpty ? tr(context, 'e.g. Therapy', 'p. ej. Terapia') : existing.join(', '),
    confirm: tr(context, 'Save template', 'Guardar plantilla'),
  );
  if (collection == null) return;
  await ref.read(studioActionsProvider).saveTemplate(title: name.trim(), body: v.note.body, collection: collection, type: v.type, icon: v.icon);
  if (context.mounted) PrismToast.success(context, message: tr(context, 'Saved as a template', 'Guardada como plantilla'));
}

/// Colour helper for member hex.
Color? hexColor(String? hex) => hex == null || hex.isEmpty ? null : AppColors.fromHex(hex);
