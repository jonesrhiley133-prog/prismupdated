part of 'block_editor.dart';

const _calloutIcons = {'note': 'info', 'tip': 'lightbulb', 'info': 'info', 'warning': 'warning', 'important': 'star', 'success': 'check', 'question': 'question'};

IconData _calloutIcon(String kind) => switch (_calloutIcons[kind]) {
  'lightbulb' => PhosphorIcons.lightbulb(),
  'warning' => PhosphorIcons.warning(),
  'star' => PhosphorIcons.star(),
  'check' => PhosphorIcons.checkCircle(),
  'question' => PhosphorIcons.question(),
  _ => PhosphorIcons.info(),
};

Color _calloutColor(String kind, ColorScheme cs, Color accent) => switch (kind) {
  'warning' => cs.error,
  'important' => cs.tertiary,
  'success' => cs.secondary,
  _ => accent,
};

TextAlign _align(String? a) => switch (a) {
  'center' => TextAlign.center,
  'right' => TextAlign.right,
  'justify' => TextAlign.justify,
  _ => TextAlign.start,
};

/// Title, note details and the "writing as" line above the blocks.
class _Header extends ConsumerWidget {
  const _Header({required this.state, required this.view, required this.look});
  final NoteEditorPaneState state;
  final NoteView view;
  final NoteLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final members = look.members;
    final books = ref.watch(noteNotebooksProvider);
    final book = books.where((b) => b.id == view.notebook).firstOrNull;
    final authors = view.authors;
    final ink = look.colors.ink;
    final muted = ink.withValues(alpha: 0.6);
    final small = theme.textTheme.labelMedium?.copyWith(color: muted);
    Widget chip(IconData icon, String label, VoidCallback onTap, {String? tooltip}) => Semantics(
      button: true,
      label: tooltip ?? label,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: muted),
              const SizedBox(width: 4),
              Flexible(
                child: Text(label, style: small, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
    final titleStyle = look.heading(1).copyWith(fontSize: (look.base.fontSize ?? 16) * 2.1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (view.icon != null)
              Padding(
                padding: const EdgeInsets.only(right: 10, top: 6),
                child: Icon(iconFor(view.icon), size: 30, color: look.colors.accent),
              ),
            Expanded(
              child: state._reading
                  ? Text(state._title.text.isEmpty ? tr(context, 'Untitled', 'Sin título') : state._title.text, style: titleStyle)
                  : TextField(
                      controller: state._title,
                      focusNode: state._titleFocus,
                      style: titleStyle,
                      maxLines: null,
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) {
                        final first = state._blocks.firstWhere((b) => b.isTextual, orElse: () => state._blocks.first);
                        state._focusBlock(first.id, offset: 0);
                      },
                      decoration: InputDecoration.collapsed(
                        hintText: tr(context, 'Untitled', 'Sin título'),
                        hintStyle: titleStyle.copyWith(color: ink.withValues(alpha: 0.3)),
                      ),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 2,
          runSpacing: 0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            chip(noteTypeIcon(view.type), noteTypeName(context, view.type), () => changeNoteType(context, ref, view), tooltip: tr(context, 'Note type', 'Tipo de nota')),
            chip(PhosphorIcons.notebook(), book?.name ?? tr(context, 'No notebook', 'Sin cuaderno'), () => moveNoteToNotebook(context, ref, [view])),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => editNoteAuthorsSheet(context, ref, view),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (authors.isEmpty) Icon(PhosphorIcons.userCircleDashed(), size: 15, color: muted) else MemberStack([for (final a in authors) members[a]], size: 18),
                    const SizedBox(width: 4),
                    Text(authors.isEmpty ? tr(context, 'Unassigned', 'Sin asignar') : authors.map((a) => members[a]?.name ?? '?').take(3).join(', '), style: small),
                  ],
                ),
              ),
            ),
            if (view.isPrivate)
              chip(
                PhosphorIcons.eyeSlash(),
                tr(context, 'Hidden', 'Oculta'),
                () => editNoteAuthorsSheet(context, ref, view),
                tooltip: tr(context, 'Hidden from previews, widgets and notifications', 'Oculta en vistas previas, widgets y notificaciones'),
              ),
            for (final t in view.tags) chip(PhosphorIcons.hash(), t, () => editNoteTagsSheet(context, ref, view)),
            chip(PhosphorIcons.tag(), view.tags.isEmpty ? tr(context, 'Add tag', 'Añadir etiqueta') : '+', () => editNoteTagsSheet(context, ref, view), tooltip: tr(context, 'Tags', 'Etiquetas')),
            if (view.reminder != null) chip(PhosphorIcons.bell(), DateFormat.MMMd(context.dateLocale).add_jm().format(view.reminder!), () => editNoteReminderSheet(context, ref, view)),
          ],
        ),
        if (!state._reading)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Row(
              children: [
                Text(tr(context, 'Writing as', 'Escribiendo como'), style: small),
                const SizedBox(width: 4),
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      final id = await pickMember(context, ref, title: tr(context, 'Writing as', 'Escribiendo como'), allowNone: true, current: state._writingAs);
                      if (id == null) return;
                      // ignore: invalid_use_of_protected_member
                      state.setState(() => state._writingAs = id.isEmpty ? null : id);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MemberDot(members[state._writingAs], size: 18),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              members[state._writingAs]?.name ?? tr(context, 'nobody in particular', 'nadie en concreto'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: small?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Icon(PhosphorIcons.caretDown(), size: 12, color: muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Divider(color: look.colors.line, height: 12),
      ],
    );
  }
}

/// One block while editing.
class EditBlock extends StatelessWidget {
  const EditBlock({super.key, required this.block, required this.index, required this.look, required this.state});
  final NoteBlock block;
  final int index;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = block;
    final author = b.author;
    final active = state._activeId == b.id;
    final handle = ReorderableDragStartListener(
      index: index,
      child: Semantics(
        label: tr(context, 'Drag to move block', 'Arrastra para mover el bloque'),
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(PhosphorIcons.dotsSixVertical(), size: 16, color: look.colors.ink.withValues(alpha: active ? 0.5 : 0.18)),
          ),
        ),
      ),
    );
    final menu = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => blockMenu(context, state, b),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Icon(PhosphorIcons.dotsThree(), size: 16, color: look.colors.ink.withValues(alpha: active ? 0.55 : 0.0)),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
        top: b.type == BlockType.heading ? look.paraGap + 6 : (listBlockTypes.contains(b.type) ? 0 : look.paraGap / 2),
        bottom: listBlockTypes.contains(b.type) ? 0 : look.paraGap / 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 18, child: handle),
          if (look.showAuthors)
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 4),
              child: author == null
                  ? const SizedBox(width: 6)
                  : Container(
                      width: 3,
                      height: 18,
                      decoration: BoxDecoration(color: memberColor(look.members[author]) ?? cs.outline, borderRadius: BorderRadius.circular(2)),
                    ),
            ),
          Expanded(child: _content(context)),
          menu,
        ],
      ),
    );
  }

  Widget _textField(BuildContext context, TextStyle style, {String? hint, int? minLines}) {
    final b = block;
    final c = state._ctl(b.id, b.text) as InlineMarkdownController;
    c.setLook(accent: look.colors.accent, ink: look.colors.ink, members: look.members);
    return Focus(
      onKeyEvent: (_, e) => state._onKey(b, e),
      child: TextField(
        controller: c,
        focusNode: state._node(b.id),
        style: style,
        maxLines: null,
        minLines: minLines,
        textAlign: _align(b.align),
        keyboardType: TextInputType.multiline,
        cursorColor: look.colors.accent,
        spellCheckConfiguration: state._spellCheck,
        onChanged: (v) => state._onBlockText(b, v),
        decoration: InputDecoration.collapsed(
          hintText: hint ?? (state._activeId == b.id && b.text.isEmpty ? tr(context, 'Type / for blocks, or just write', 'Escribe / para bloques, o simplemente escribe') : null),
          hintStyle: style.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = block;
    final base = b.size == null ? look.base : look.base.copyWith(fontSize: (look.base.fontSize ?? 16) * b.size!);
    final ink = look.colors.ink;
    switch (b.type) {
      case BlockType.paragraph:
        return _textField(context, base);
      case BlockType.heading:
        return _textField(context, look.heading(b.level), hint: tr(context, 'Heading', 'Título'));
      case BlockType.bullet:
      case BlockType.numbered:
      case BlockType.todo:
        final marker = switch (b.type) {
          BlockType.todo => Semantics(
            checked: b.checked,
            label: b.checked ? tr(context, 'Done', 'Hecho') : tr(context, 'Not done', 'Pendiente'),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                // ignore: invalid_use_of_protected_member
                state.setState(() => b.checked = !b.checked);
                state._changed(structural: true);
              },
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(b.checked ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square(), size: 20, color: b.checked ? look.colors.accent : ink.withValues(alpha: 0.55)),
              ),
            ),
          ),
          BlockType.numbered => Text(
            '${_numberOf(state._blocks, index)}.',
            style: base.copyWith(color: ink.withValues(alpha: 0.7), fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          _ => Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(const ['•', '◦', '▪'][b.indent % 3], style: base.copyWith(color: look.colors.accent)),
          ),
        };
        final extras = <Widget>[
          if (b.due != null)
            _MiniPill(icon: PhosphorIcons.calendarBlank(), label: DateFormat.MMMd(context.dateLocale).format(b.due!), color: b.due!.isBefore(DateTime.now()) && !b.checked ? cs.error : null),
          if (b.assignee != null) MemberDot(look.members[b.assignee], size: 18),
        ];
        return Padding(
          padding: EdgeInsets.only(left: 22.0 * b.indent),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                child: Align(alignment: Alignment.topLeft, child: marker),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _textField(
                      context,
                      b.checked ? base.copyWith(decoration: TextDecoration.lineThrough, color: ink.withValues(alpha: 0.5)) : base,
                      hint: b.type == BlockType.todo ? tr(context, 'To do', 'Tarea') : tr(context, 'List item', 'Elemento'),
                    ),
                    if ((b.description ?? '').isNotEmpty)
                      Text(
                        b.description!,
                        style: base.copyWith(fontSize: (base.fontSize ?? 16) * 0.82, color: ink.withValues(alpha: 0.6)),
                      ),
                  ],
                ),
              ),
              ...extras.map((w) => Padding(padding: const EdgeInsets.only(left: 4, top: 2), child: w)),
            ],
          ),
        );
      case BlockType.quote:
        return Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: look.colors.accent.withValues(alpha: 0.6), width: 3)),
          ),
          child: _textField(
            context,
            base.copyWith(fontStyle: FontStyle.italic, color: ink.withValues(alpha: 0.85)),
            hint: tr(context, 'Quote', 'Cita'),
          ),
        );
      case BlockType.callout:
        return _CalloutEdit(block: b, look: look, state: state);
      case BlockType.divider:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(color: ink.withValues(alpha: 0.25), thickness: 1),
        );
      case BlockType.code:
        return _CodeEdit(block: b, look: look, state: state);
      case BlockType.math:
        return _MathEdit(block: b, look: look, state: state);
      case BlockType.table:
        return _TableEdit(block: b, look: look, state: state);
      case BlockType.toggle:
        return _ToggleEdit(block: b, look: look, state: state);
      case BlockType.image:
      case BlockType.video:
      case BlockType.audio:
        return _MediaEdit(block: b, look: look, state: state);
      case BlockType.file:
        return _FileTile(block: b, look: look);
      case BlockType.sketch:
        return _SketchTile(block: b, look: look, state: state);
    }
  }
}

int _numberOf(List<NoteBlock> blocks, int index) {
  final b = blocks[index];
  var n = 1;
  for (var j = index - 1; j >= 0; j--) {
    final p = blocks[j];
    if (!listBlockTypes.contains(p.type)) break;
    if (p.indent < b.indent) break;
    if (p.indent == b.indent) {
      if (p.type != BlockType.numbered) break;
      n++;
    }
  }
  return n;
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: c.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 3),
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
        ],
      ),
    );
  }
}

class _CalloutEdit extends StatelessWidget {
  const _CalloutEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = block;
    final color = _calloutColor(b.kind, cs, look.colors.accent);
    final title = state._ctl('${b.id}:title', b.title);
    final body = state._ctl(b.id, b.text) as InlineMarkdownController;
    body.setLook(accent: look.colors.accent, ink: look.colors.ink, members: look.members);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrismPopupMenu<String>(
            icon: _calloutIcon(b.kind),
            tooltip: tr(context, 'Callout style', 'Estilo del aviso'),
            onSelected: (k) {
              // ignore: invalid_use_of_protected_member
              state.setState(() => b.kind = k);
              state._changed(structural: true);
            },
            items: [for (final k in calloutKinds) PrismMenuItem(value: k, label: k[0].toUpperCase() + k.substring(1), icon: _calloutIcon(k))],
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: title,
                  focusNode: state._node('${b.id}:title'),
                  style: look.base.copyWith(fontWeight: FontWeight.w700, color: color),
                  onChanged: (v) {
                    b.title = v;
                    state._changed();
                  },
                  decoration: InputDecoration.collapsed(
                    hintText: tr(context, 'Title (optional)', 'Título (opcional)'),
                    hintStyle: look.base.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: body,
                  focusNode: state._node(b.id),
                  style: look.base,
                  maxLines: null,
                  onChanged: (v) {
                    b.text = v;
                    state._changed();
                  },
                  decoration: InputDecoration.collapsed(
                    hintText: tr(context, 'Write something', 'Escribe algo'),
                    hintStyle: look.base.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeEdit extends StatelessWidget {
  const _CodeEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  static const langs = [
    '',
    'dart',
    'python',
    'javascript',
    'typescript',
    'java',
    'kotlin',
    'swift',
    'c',
    'cpp',
    'csharp',
    'go',
    'rust',
    'ruby',
    'php',
    'sql',
    'html',
    'css',
    'json',
    'yaml',
    'bash',
    'lua',
  ];

  @override
  Widget build(BuildContext context) {
    final b = block;
    final dark = ThemeData.estimateBrightnessForColor(look.colors.paper) == Brightness.dark;
    final c = state._ctl(b.id, b.text, code: true, lang: b.lang) as CodeHighlightController;
    c
      ..lang = b.lang
      ..keyword = dark ? const Color(0xFFC792EA) : const Color(0xFF7B30B5)
      ..string = dark ? const Color(0xFFC3E88D) : const Color(0xFF2E7D32)
      ..comment = look.colors.ink.withValues(alpha: 0.45)
      ..number = dark ? const Color(0xFFF78C6C) : const Color(0xFFB85C00)
      ..type = dark ? const Color(0xFF82AAFF) : const Color(0xFF00695C);
    final style = look.base.copyWith(fontFamily: 'monospace', fontFamilyFallback: const ['Courier New', 'Courier'], fontSize: (look.base.fontSize ?? 16) * 0.85, height: 1.4);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(color: look.colors.ink.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(PhosphorIcons.code(), size: 14, color: look.colors.ink.withValues(alpha: 0.5)),
              const SizedBox(width: 6),
              PrismSelect<String>.compact(
                value: langs.contains(b.lang) ? b.lang : '',
                items: [for (final l in langs) PrismSelectItem(value: l, label: l.isEmpty ? tr(context, 'Plain text', 'Texto plano') : l)],
                onChanged: (l) {
                  // ignore: invalid_use_of_protected_member
                  state.setState(() => b.lang = l ?? '');
                  state._changed(structural: true);
                },
              ),
              const Spacer(),
              PrismIconButton(
                icon: PhosphorIcons.copy(),
                size: 30,
                iconSize: 15,
                tooltip: tr(context, 'Copy code', 'Copiar código'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: b.text));
                  if (context.mounted) PrismToast.success(context, message: tr(context, 'Copied', 'Copiado'));
                },
              ),
            ],
          ),
          TextField(
            controller: c,
            focusNode: state._node(b.id),
            style: style,
            maxLines: null,
            minLines: 2,
            onChanged: (v) {
              b.text = v;
              state._changed();
            },
            decoration: InputDecoration.collapsed(
              hintText: tr(context, 'Code', 'Código'),
              hintStyle: style.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MathEdit extends StatefulWidget {
  const _MathEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  State<_MathEdit> createState() => _MathEditState();
}

class _MathEditState extends State<_MathEdit> {
  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final look = widget.look;
    final c = widget.state._ctl(b.id, b.text);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: look.colors.ink.withValues(alpha: 0.15)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            b.text.trim().isEmpty ? '∑' : texToUnicode(b.text),
            textAlign: TextAlign.center,
            style: look.base.copyWith(fontSize: (look.base.fontSize ?? 16) * 1.25, fontStyle: FontStyle.italic, fontFamily: 'serif', fontFamilyFallback: const ['Times New Roman', 'Georgia']),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c,
            focusNode: widget.state._node(b.id),
            style: look.base.copyWith(fontFamily: 'monospace', fontSize: (look.base.fontSize ?? 16) * 0.82, color: look.colors.ink.withValues(alpha: 0.7)),
            maxLines: null,
            onChanged: (v) {
              b.text = v;
              setState(() {});
              widget.state._changed();
            },
            decoration: InputDecoration.collapsed(
              hintText: r'TeX, e.g. \frac{a}{b} + x^{2}',
              hintStyle: look.base.copyWith(color: look.colors.ink.withValues(alpha: 0.3), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableEdit extends StatelessWidget {
  const _TableEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final rows = b.rows ??= [
      ['', ''],
      ['', ''],
    ];
    final cols = rows.fold<int>(1, (m, r) => r.length > m ? r.length : m);
    for (final r in rows) {
      while (r.length < cols) {
        r.add('');
      }
    }
    final border = look.colors.ink.withValues(alpha: 0.18);
    void edit(void Function() f) {
      // ignore: invalid_use_of_protected_member
      state.setState(() {
        f();
        for (final k in state._ctls.keys.where((k) => k.startsWith('${b.id}:c')).toList()) {
          state._ctls.remove(k)?.dispose();
        }
      });
      state._changed(structural: true);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: TableBorder.all(color: border),
            children: [
              for (final (ri, r) in rows.indexed)
                TableRow(
                  decoration: ri == 0 ? BoxDecoration(color: look.colors.ink.withValues(alpha: 0.05)) : null,
                  children: [
                    for (var ci = 0; ci < cols; ci++)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 90, maxWidth: 260),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: TextField(
                            controller: state._ctl('${b.id}:c$ri:$ci', r[ci]),
                            style: look.base.copyWith(fontSize: (look.base.fontSize ?? 16) * 0.92, fontWeight: ri == 0 ? FontWeight.w700 : null),
                            maxLines: null,
                            onChanged: (v) {
                              r[ci] = v.replaceAll('\n', ' ');
                              state._changed();
                            },
                            decoration: const InputDecoration.collapsed(hintText: ''),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 2,
          children: [
            PrismIconButton(
              icon: PhosphorIcons.rows(),
              size: 30,
              iconSize: 15,
              tooltip: tr(context, 'Add row', 'Añadir fila'),
              onPressed: () => edit(() => rows.add(List.filled(cols, '', growable: true))),
            ),
            PrismIconButton(
              icon: PhosphorIcons.columns(),
              size: 30,
              iconSize: 15,
              tooltip: tr(context, 'Add column', 'Añadir columna'),
              onPressed: () => edit(() {
                for (final r in rows) {
                  r.add('');
                }
              }),
            ),
            PrismIconButton(
              icon: PhosphorIcons.minusCircle(),
              size: 30,
              iconSize: 15,
              tooltip: tr(context, 'Remove last row', 'Quitar última fila'),
              enabled: rows.length > 1,
              onPressed: () => edit(rows.removeLast),
            ),
            PrismIconButton(
              icon: PhosphorIcons.minusSquare(),
              size: 30,
              iconSize: 15,
              tooltip: tr(context, 'Remove last column', 'Quitar última columna'),
              enabled: cols > 1,
              onPressed: () => edit(() {
                for (final r in rows) {
                  r.removeLast();
                }
              }),
            ),
          ],
        ),
      ],
    );
  }
}

class _ToggleEdit extends StatelessWidget {
  const _ToggleEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final open = b.attrs['open'] == '1';
    final body = state._ctl(b.id, b.text) as InlineMarkdownController;
    body.setLook(accent: look.colors.accent, ink: look.colors.ink, members: look.members);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              expanded: open,
              label: open ? tr(context, 'Collapse section', 'Contraer sección') : tr(context, 'Expand section', 'Expandir sección'),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  // ignore: invalid_use_of_protected_member
                  state.setState(() => open ? b.attrs.remove('open') : b.attrs['open'] = '1');
                  state._changed(structural: true);
                },
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(open ? PhosphorIcons.caretDown() : PhosphorIcons.caretRight(), size: 16, color: look.colors.accent),
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: state._ctl('${b.id}:title', b.title),
                focusNode: state._node('${b.id}:title'),
                style: look.base.copyWith(fontWeight: FontWeight.w600),
                onChanged: (v) {
                  b.title = v;
                  state._changed();
                },
                decoration: InputDecoration.collapsed(
                  hintText: tr(context, 'Section title', 'Título de la sección'),
                  hintStyle: look.base.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
                ),
              ),
            ),
          ],
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 4),
            child: TextField(
              controller: body,
              focusNode: state._node(b.id),
              style: look.base,
              maxLines: null,
              minLines: 1,
              onChanged: (v) {
                b.text = v;
                state._changed();
              },
              decoration: InputDecoration.collapsed(
                hintText: tr(context, 'Hidden until opened', 'Oculto hasta abrirlo'),
                hintStyle: look.base.copyWith(color: look.colors.ink.withValues(alpha: 0.3)),
              ),
            ),
          ),
      ],
    );
  }
}

class _MediaEdit extends StatelessWidget {
  const _MediaEdit({required this.block, required this.look, required this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final b = block;
    final width = (b.width ?? 1).clamp(0.2, 1.0);
    final caption = state._ctl('${b.id}:cap', b.text);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth * width;
        return Align(
          alignment: switch (b.align) {
            'center' => Alignment.center,
            'right' => Alignment.centerRight,
            _ => Alignment.centerLeft,
          },
          child: SizedBox(
            width: w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: b.type == BlockType.audio ? 80 : 520, minHeight: 48),
                    child: NoteMedia(src: b.src, fit: BoxFit.contain),
                  ),
                ),
                if (b.type == BlockType.image)
                  Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: width,
                          min: 0.2,
                          max: 1,
                          divisions: 16,
                          label: '${(width * 100).round()}%',
                          semanticFormatterCallback: (v) => tr(context, 'Width ${(v * 100).round()} percent', 'Ancho ${(v * 100).round()} por ciento'),
                          onChanged: (v) {
                            // ignore: invalid_use_of_protected_member
                            state.setState(() => v >= 0.99 ? b.attrs.remove('width') : b.attrs['width'] = v.toStringAsFixed(2));
                            state._changed();
                          },
                        ),
                      ),
                    ],
                  ),
                TextField(
                  controller: caption,
                  textAlign: TextAlign.center,
                  style: look.base.copyWith(fontSize: (look.base.fontSize ?? 16) * 0.82, color: look.colors.ink.withValues(alpha: 0.65)),
                  onChanged: (v) {
                    b.text = v.replaceAll(RegExp(r'[\[\]\n]'), '');
                    state._changed();
                  },
                  decoration: InputDecoration.collapsed(
                    hintText: tr(context, 'Add a caption', 'Añade un pie de foto'),
                    hintStyle: look.base.copyWith(fontSize: 13, color: look.colors.ink.withValues(alpha: 0.3)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({required this.block, required this.look});
  final NoteBlock block;
  final NoteLook look;

  @override
  Widget build(BuildContext context) => Material(
    color: look.colors.ink.withValues(alpha: 0.05),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => openMediaItem(context, block.src),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(PhosphorIcons.paperclip(), color: look.colors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(block.text.isEmpty ? tr(context, 'Attachment', 'Adjunto') : block.text, style: look.base, overflow: TextOverflow.ellipsis),
            ),
            Icon(PhosphorIcons.arrowSquareOut(), size: 16, color: look.colors.ink.withValues(alpha: 0.5)),
          ],
        ),
      ),
    ),
  );
}

class _SketchTile extends StatelessWidget {
  const _SketchTile({required this.block, required this.look, this.state});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState? state;

  @override
  Widget build(BuildContext context) {
    final data = SketchData.decode(block.text);
    final st = state;
    return Semantics(
      button: st != null,
      label: tr(context, 'Drawing, ${data.strokes.length} strokes. ${st != null ? 'Tap to edit.' : ''}', 'Dibujo, ${data.strokes.length} trazos. ${st != null ? 'Toca para editar.' : ''}'),
      child: GestureDetector(
        onTap: st == null
            ? null
            : () async {
                final out = await editSketch(context, block.text);
                if (out == null) return;
                // ignore: invalid_use_of_protected_member
                st.setState(() => block.text = out);
                st._changed(structural: true);
              },
        child: AspectRatio(
          aspectRatio: data.width / data.height,
          child: Container(
            decoration: BoxDecoration(
              color: data.background == 'dark' ? const Color(0xFF1D1E22) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: look.colors.ink.withValues(alpha: 0.15)),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: SketchPainter(data, line: Colors.black.withValues(alpha: 0.08))),
                ),
                if (data.strokes.isEmpty && st != null)
                  Center(
                    child: Text(tr(context, 'Tap to draw', 'Toca para dibujar'), style: TextStyle(color: Colors.black.withValues(alpha: 0.4))),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Reading ───────────────────────────────

/// One block, read-only.
class ReadBlock extends ConsumerWidget {
  const ReadBlock({super.key, required this.block, required this.look, required this.state, required this.index});
  final NoteBlock block;
  final NoteLook look;
  final NoteEditorPaneState state;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final b = block;
    final ink = look.colors.ink;
    final base = b.size == null ? look.base : look.base.copyWith(fontSize: (look.base.fontSize ?? 16) * b.size!);
    Widget inline(String s, TextStyle st) => InlineText(
      s,
      style: st,
      accent: look.colors.accent,
      ink: ink,
      members: look.members,
      textAlign: _align(b.align),
      onWiki: state.openWikiLink,
      onLink: (u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication),
    );
    final child = switch (b.type) {
      BlockType.paragraph => inline(b.text, base),
      BlockType.heading => inline(b.text, look.heading(b.level)),
      BlockType.bullet || BlockType.numbered || BlockType.todo => Padding(
        padding: EdgeInsets.only(left: 22.0 * b.indent),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: switch (b.type) {
                BlockType.todo => Semantics(
                  checked: b.checked,
                  child: InkWell(
                    onTap: () {
                      // ignore: invalid_use_of_protected_member
                      state.setState(() => b.checked = !b.checked);
                      state._changed(structural: true);
                    },
                    child: Icon(b.checked ? PhosphorIcons.checkSquare(PhosphorIconsStyle.fill) : PhosphorIcons.square(), size: 20, color: b.checked ? look.colors.accent : ink.withValues(alpha: 0.55)),
                  ),
                ),
                BlockType.numbered => Text('${_numberOf(state._blocks, index)}.', style: base.copyWith(color: ink.withValues(alpha: 0.7))),
                _ => Text(const ['•', '◦', '▪'][b.indent % 3], style: base.copyWith(color: look.colors.accent)),
              },
            ),
            Expanded(
              child: inline(b.text, b.checked ? base.copyWith(decoration: TextDecoration.lineThrough, color: ink.withValues(alpha: 0.5)) : base),
            ),
            if (b.due != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: _MiniPill(icon: PhosphorIcons.calendarBlank(), label: DateFormat.MMMd(context.dateLocale).format(b.due!)),
              ),
            if (b.assignee != null) Padding(padding: const EdgeInsets.only(left: 4), child: MemberDot(look.members[b.assignee], size: 18)),
          ],
        ),
      ),
      BlockType.quote => Container(
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: look.colors.accent.withValues(alpha: 0.6), width: 3)),
        ),
        child: inline(b.text, base.copyWith(fontStyle: FontStyle.italic)),
      ),
      BlockType.callout => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _calloutColor(b.kind, cs, look.colors.accent).withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _calloutColor(b.kind, cs, look.colors.accent).withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_calloutIcon(b.kind), color: _calloutColor(b.kind, cs, look.colors.accent), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (b.title.isNotEmpty)
                    Text(
                      b.title,
                      style: base.copyWith(fontWeight: FontWeight.w700, color: _calloutColor(b.kind, cs, look.colors.accent)),
                    ),
                  if (b.text.isNotEmpty) inline(b.text, base),
                ],
              ),
            ),
          ],
        ),
      ),
      BlockType.divider => Divider(color: ink.withValues(alpha: 0.25)),
      BlockType.code => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: ink.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
        child: SelectableText.rich(
          (CodeHighlightController(text: b.text, lang: b.lang)
                ..comment = ink.withValues(alpha: 0.45)
                ..keyword = look.colors.accent)
              .buildTextSpan(
                context: context,
                style: base.copyWith(fontFamily: 'monospace', fontSize: (base.fontSize ?? 16) * 0.85),
                withComposing: false,
              ),
        ),
      ),
      BlockType.math => Center(
        child: Text(
          texToUnicode(b.text),
          style: base.copyWith(fontSize: (base.fontSize ?? 16) * 1.25, fontStyle: FontStyle.italic, fontFamily: 'serif'),
        ),
      ),
      BlockType.table => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: ink.withValues(alpha: 0.18)),
          children: [
            for (final (ri, r) in (b.rows ?? const <List<String>>[]).indexed)
              TableRow(
                decoration: ri == 0 ? BoxDecoration(color: ink.withValues(alpha: 0.05)) : null,
                children: [
                  for (final c in r)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: inline(c, ri == 0 ? base.copyWith(fontWeight: FontWeight.w700) : base),
                    ),
                ],
              ),
          ],
        ),
      ),
      BlockType.toggle => _ReadToggle(block: b, look: look, inline: inline),
      BlockType.image || BlockType.video || BlockType.audio => Column(
        children: [
          FractionallySizedBox(
            widthFactor: (b.width ?? 1).clamp(0.2, 1.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 560),
                child: NoteMedia(src: b.src),
              ),
            ),
          ),
          if (b.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                b.text,
                style: base.copyWith(fontSize: (base.fontSize ?? 16) * 0.82, color: ink.withValues(alpha: 0.65)),
              ),
            ),
        ],
      ),
      BlockType.file => _FileTile(block: b, look: look),
      BlockType.sketch => _SketchTile(block: b, look: look),
    };
    final author = b.author;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: listBlockTypes.contains(b.type) ? 1 : look.paraGap / 2 + 1),
      child: look.showAuthors && author != null
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(margin: const EdgeInsets.only(top: 5, right: 8), width: 3, height: 18, color: memberColor(look.members[author]) ?? cs.outline),
                Expanded(child: child),
              ],
            )
          : child,
    );
  }
}

class _ReadToggle extends StatefulWidget {
  const _ReadToggle({required this.block, required this.look, required this.inline});
  final NoteBlock block;
  final NoteLook look;
  final Widget Function(String, TextStyle) inline;

  @override
  State<_ReadToggle> createState() => _ReadToggleState();
}

class _ReadToggleState extends State<_ReadToggle> {
  late bool _open = widget.block.attrs['open'] == '1';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        button: true,
        expanded: _open,
        child: InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Row(
            children: [
              Icon(_open ? PhosphorIcons.caretDown() : PhosphorIcons.caretRight(), size: 16, color: widget.look.colors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(widget.block.title, style: widget.look.base.copyWith(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
      if (_open) Padding(padding: const EdgeInsets.only(left: 22, top: 4), child: widget.inline(widget.block.text, widget.look.base)),
    ],
  );
}

/// The live read-only copy shown beside the editor in split view.
class _ReadingCopy extends StatelessWidget {
  const _ReadingCopy({required this.state, required this.view, required this.style, required this.colors, required this.members});
  final NoteEditorPaneState state;
  final NoteView view;
  final NoteStyle style;
  final PaperColors colors;
  final Map<String, Member> members;

  @override
  Widget build(BuildContext context) {
    final base = noteFontStyle(style.font, Theme.of(context).textTheme.bodyLarge!.copyWith(fontSize: style.size, height: style.lineHeight, color: colors.ink));
    final look = NoteLook(colors: colors, style: style, base: base, members: members, paraGap: style.paragraph / 2, showAuthors: false);
    return ColoredBox(
      color: colors.paper,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(style.margin.clamp(12, 48), 24, style.margin.clamp(12, 48), 120),
        itemCount: state._blocks.length + 1,
        itemBuilder: (context, i) => i == 0
            ? Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(state._title.text, style: look.heading(1)),
              )
            : ReadBlock(block: state._blocks[i - 1], look: look, state: state, index: i - 1),
      ),
    );
  }
}

class _SlashMenu extends StatelessWidget {
  const _SlashMenu({required this.state});
  final NoteEditorPaneState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = state._slashItems();
    return Padding(
      padding: const EdgeInsets.only(left: 18, top: 4, bottom: 8),
      child: Align(
        alignment: Alignment.topLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340, maxHeight: 320),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: items.isEmpty
              ? Padding(padding: const EdgeInsets.all(14), child: Text(tr(context, 'No matching blocks', 'Ningún bloque coincide')))
              : ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final it = items[i];
                    final sel = i == state._slashSel;
                    return Semantics(
                      button: true,
                      selected: sel,
                      child: InkWell(
                        onTap: () {
                          // ignore: invalid_use_of_protected_member
                          state.setState(() => state._slashSel = i);
                          state._runSlash();
                        },
                        child: Container(
                          color: sel ? cs.primary.withValues(alpha: 0.10) : null,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Icon(it.icon, size: 18, color: sel ? cs.primary : cs.onSurfaceVariant),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(it.label(context), style: Theme.of(context).textTheme.bodyMedium),
                                    if (it.hint != null) Text(it.hint!(context), style: Theme.of(context).textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
