part of 'notes_workspace.dart';

enum NoteCardKind { masonry, compact, grid, sticky, pinned }

/// What a card shows from a note's body, worked out once per note version.
class _CardInfo {
  _CardInfo(Note n) {
    final blocks = parseBlocks(n.body);
    for (final b in blocks) {
      switch (b.type) {
        case BlockType.image:
          images.add(b.src);
        case BlockType.audio:
          audio.add((b.src, b.text));
        case BlockType.file:
          files.add((b.text.isEmpty ? 'File' : b.text, b.src));
        case BlockType.video:
          videos++;
        case BlockType.sketch:
          sketches++;
        default:
          break;
      }
    }
    for (final m in _linkRe.allMatches(n.body)) {
      final url = m.group(2)!;
      if (links.every((l) => l.$2 != url)) links.add((m.group(1)!, url));
    }
    for (final m in _bareUrlRe.allMatches(n.body)) {
      final url = m.group(0)!;
      if (links.every((l) => l.$2 != url)) links.add(('', url));
    }
    checklist = checklistItems(n.body);
  }

  static final _linkRe = RegExp(r'(?<!!)\[([^\]]+)\]\((https?://[^)\s]+)\)');
  static final _bareUrlRe = RegExp(r'(?<![(\[])https?://[^\s)\]]+');

  final images = <String>[];
  final audio = <(String, String)>[];
  final files = <(String, String)>[];
  final links = <(String, String)>[];
  int videos = 0, sketches = 0;
  late final List<(String, bool)> checklist;
}

final _cardInfo = Expando<_CardInfo>('noteCardInfo');
_CardInfo _infoOf(Note n) => _cardInfo[n] ??= _CardInfo(n);

/// Default looks for the sticky-note board, used only for display when a
/// note has no look of its own (nothing is saved).
const _stickyLooks = ['sticky-yellow', 'sticky-pink', 'washi-mint', 'pastel-clouds', 'legal-pad', 'dotted'];

String cardDate(BuildContext context, DateTime t, String style) => switch (style) {
  'short' => DateFormat.MMMd(context.dateLocale).format(t),
  'long' => DateFormat.yMMMd(context.dateLocale).add_jm().format(t),
  _ => relTime(context, t),
};

/// One note in the library. Watches only its own note, so a change to
/// another note (or a checklist tick here) rebuilds just this card.
class NoteCard extends ConsumerWidget {
  const NoteCard({super.key, required this.id, required this.state, required this.kind, required this.cfg, this.height, this.selected = false, this.selecting = false, this.open = false});
  final String id;
  final NotesWorkspaceState state;
  final NoteCardKind kind;
  final NoteCardConfig cfg;
  final double? height;
  final bool selected;
  final bool selecting;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(noteViewByIdProvider(id));
    if (v == null) return const SizedBox.shrink();
    final members = ref.watch(noteMembersProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final p = cfg.prefs;
    final ds = p.densityScale;
    final compact = kind == NoteCardKind.compact;
    final pinnedKind = kind == NoteCardKind.pinned;
    final fixed = height != null;

    var look = v.look;
    if (kind == NoteCardKind.sticky && look.preset == null && look.color == null && look.image == null) {
      look = look.copyWith(preset: _stickyLooks[id.hashCode.abs() % _stickyLooks.length]);
    }
    final author = members[v.note.memberId];
    final authorAccent = v.color != null ? Color(v.color!) : (cfg.inheritAccent ? memberColor(author) : null);
    final r = ResolvedLook.of(theme, look, authorAccent: authorAccent, decorations: cfg.decorations, surface: cs.surfaceContainerHigh);
    final hidden = v.isPrivate && !cfg.privatePreviews;
    final info = hidden ? null : _infoOf(v.note);
    final title = v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title;
    final pad = (compact ? p.padding * 0.75 : p.padding) * ds;
    final titleStyle = (switch (p.titleSize) {
      's' => theme.textTheme.titleSmall,
      'l' => theme.textTheme.titleLarge,
      _ => theme.textTheme.titleMedium,
    })?.copyWith(fontWeight: FontWeight.w700, color: r.text, height: 1.2);
    final bodyStyle = theme.textTheme.bodySmall?.copyWith(color: r.subtle, height: 1.35);
    final previewLines = pinnedKind ? 3 : (compact ? math.max(1, p.previewLines - 2) : p.previewLines);
    final hasChecklist = info != null && info.checklist.isNotEmpty && p.showChecklist;
    var preview = hidden ? '' : notePreview(_withoutChecklist(v.note.body, hasChecklist), max: previewLines * 60);
    if (preview == title || (v.note.title.trim().isEmpty && preview.startsWith(title.replaceAll('…', '')))) preview = '';

    final image = info == null || !p.showAttachments || pinnedKind ? null : (v.cover ?? info.images.firstOrNull);
    final extraImage = image != null && info != null && v.cover == null && info.images.length > 1 && !compact && !fixed ? info.images[1] : null;

    final children = <Widget>[
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (selecting)
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 1),
            child: Icon(selected ? PhosphorIcons.checkCircle(PhosphorIconsStyle.fill) : PhosphorIcons.circle(), size: 20, color: selected ? r.accent : r.subtle),
          ),
        if (!r.plain || authorAccent != null || look.accent != null)
          Container(width: 3, height: 18, margin: const EdgeInsets.only(right: 8, top: 2), decoration: BoxDecoration(color: r.accent, borderRadius: BorderRadius.circular(2))),
        Expanded(child: Text(title, maxLines: pinnedKind ? 2 : 3, overflow: TextOverflow.ellipsis, style: titleStyle)),
        if (pinnedKind)
          Padding(padding: const EdgeInsets.only(left: 6, top: 2), child: Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), size: 16, color: r.accent))
        else if (!selecting)
          _CardMenuButton(color: r.subtle, onTap: () => state.noteMenu(v)),
      ]),
      if (hidden) ...[
        SizedBox(height: 6 * ds),
        Row(children: [
          Icon(PhosphorIcons.eyeSlash(), size: 14, color: r.subtle),
          const SizedBox(width: 6),
          Expanded(child: Text(tr(context, 'Hidden from previews', 'Oculta en vistas previas'), style: bodyStyle?.copyWith(fontStyle: FontStyle.italic))),
        ]),
      ] else if (preview.isNotEmpty) ...[
        SizedBox(height: 6 * ds),
        if (fixed)
          Expanded(child: Text(preview, overflow: TextOverflow.fade, style: bodyStyle))
        else
          Text(preview, maxLines: previewLines, overflow: TextOverflow.ellipsis, style: bodyStyle),
      ],
      if (hasChecklist && !pinnedKind) ...[
        SizedBox(height: 8 * ds),
        _ChecklistPreview(note: v.note, items: info.checklist, max: compact ? 3 : (fixed ? 2 : 5), look: r, state: state),
      ],
      if (info != null && p.showAttachments && !pinnedKind && !fixed) ...[
        for (final (src, label) in info.audio.take(1)) ...[SizedBox(height: 8 * ds), _AudioRow(src: src, label: label, look: r)],
        for (final (t, url) in info.links.take(compact ? 1 : 2)) ...[SizedBox(height: 8 * ds), _LinkRow(title: t, url: url, look: r)],
        for (final (name, _) in info.files.take(compact ? 1 : 2)) ...[SizedBox(height: 8 * ds), _FileRow(name: name, look: r)],
      ],
      if (fixed && !(preview.isNotEmpty && !hidden)) const Spacer(),
      if (p.showMeta) ...[SizedBox(height: 10 * ds), _CardFooter(view: v, look: r, prefs: p, members: members, dateStyle: cfg.dateStyle, info: info, pinned: pinnedKind)],
    ];

    Widget body = Padding(
      padding: EdgeInsets.all(pad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: fixed ? MainAxisSize.max : MainAxisSize.min, children: children),
    );
    if (image != null) {
      final h = (compact ? 80.0 : 118.0) * ds;
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: fixed ? MainAxisSize.max : MainAxisSize.min, children: [
        SizedBox(
          height: h,
          child: Row(children: [
            Expanded(child: _CardImage(src: image)),
            if (extraImage != null) ...[const SizedBox(width: 2), Expanded(child: _CardImage(src: extraImage))],
          ]),
        ),
        if (fixed) Expanded(child: body) else body,
      ]);
    }

    final radius = look.radius ?? p.radius;
    Widget card = NoteCardSurface(
      look: r,
      radius: radius,
      seed: id.hashCode,
      detail: cfg.detail,
      selected: selected || open,
      imageBuilder: (src) => NoteMedia(src: src, fit: BoxFit.cover),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: () => selecting ? state.toggleSelect(id) : state.openNote(id),
          onLongPress: () => state.toggleSelect(id),
          onSecondaryTap: () => state.noteMenu(v),
          child: body,
        ),
      ),
    );
    if (fixed) card = SizedBox(height: height, child: card);
    if (kind == NoteCardKind.sticky) {
      final tilt = ((id.hashCode.abs() % 5) - 2) * 0.012;
      card = Transform.rotate(angle: tilt, child: card);
    }
    return Semantics(
      button: true,
      selected: selected || open,
      label: [title, if (v.pinned) tr(context, 'pinned', 'fijada'), if (!hidden) preview].join('. '),
      child: card,
    );
  }

  /// The body without checklist lines (they're shown as checkboxes).
  static String _withoutChecklist(String body, bool strip) => strip ? body.replaceAll(RegExp(r'^\s*[-*]\s+\[[ xX]\].*$', multiLine: true), '') : body;
}

class _CardMenuButton extends StatelessWidget {
  const _CardMenuButton({required this.color, required this.onTap});
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr(context, 'Note actions', 'Acciones de la nota'),
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: Padding(padding: const EdgeInsets.only(left: 6, bottom: 4), child: Icon(PhosphorIcons.dotsThreeVertical(PhosphorIconsStyle.bold), size: 18, color: color)),
    ),
  );
}

class _CardImage extends StatelessWidget {
  const _CardImage({required this.src});
  final String src;

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: ClipRect(child: NoteMedia(src: src, fit: BoxFit.cover)));
}

/// Tickable checklist items, a progress bar and "done/total".
class _ChecklistPreview extends ConsumerWidget {
  const _ChecklistPreview({required this.note, required this.items, required this.max, required this.look, required this.state});
  final Note note;
  final List<(String, bool)> items;
  final int max;
  final ResolvedLook look;
  final NotesWorkspaceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = items.where((i) => i.$2).length;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 180);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < items.length && i < max; i++)
        Semantics(
          checked: items[i].$2,
          label: items[i].$1,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              state.holdOrder();
              unawaited(ref.read(noteActionsProvider).toggleChecklist(note, i));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AnimatedContainer(
                  duration: dur,
                  width: 17,
                  height: 17,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: items[i].$2 ? look.accent : Colors.transparent,
                    border: Border.all(color: items[i].$2 ? look.accent : look.subtle, width: 1.5),
                  ),
                  child: items[i].$2 ? Icon(PhosphorIcons.check(PhosphorIconsStyle.bold), size: 10, color: ThemeData.estimateBrightnessForColor(look.accent) == Brightness.dark ? Colors.white : Colors.black) : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: dur,
                    style: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
                      color: items[i].$2 ? look.subtle : look.text,
                      decoration: items[i].$2 ? TextDecoration.lineThrough : null,
                      decorationColor: look.subtle,
                    ),
                    child: Text(items[i].$1.isEmpty ? '…' : items[i].$1, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ]),
            ),
          ),
        ),
      if (items.length > max) Padding(padding: const EdgeInsets.only(left: 25, top: 2), child: Text(tr(context, '+${items.length - max} more', '+${items.length - max} más'), style: theme.textTheme.labelSmall?.copyWith(color: look.subtle))),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 5,
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: look.subtle.withValues(alpha: 0.2))),
                AnimatedFractionallySizedBox(duration: dur, curve: Curves.easeOutCubic, widthFactor: items.isEmpty ? 0 : done / items.length, heightFactor: 1, child: ColoredBox(color: look.accent)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$done/${items.length}', style: theme.textTheme.labelSmall?.copyWith(color: look.subtle, fontWeight: FontWeight.w600)),
      ]),
    ]);
  }
}

/// A recording: waveform, play/pause.
class _AudioRow extends StatelessWidget {
  const _AudioRow({required this.src, required this.label, required this.look});
  final String src;
  final String label;
  final ResolvedLook look;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 2, 10, 2),
    decoration: BoxDecoration(color: look.text.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      AudioClip(id: src),
      const SizedBox(width: 4),
      Expanded(child: SizedBox(height: 26, child: RepaintBoundary(child: CustomPaint(painter: _WavePainter(seed: src.hashCode, color: look.accent))))),
    ]),
  );
}

class _WavePainter extends CustomPainter {
  const _WavePainter({required this.seed, required this.color});
  final int seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final p = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2;
    for (var x = 2.0; x < size.width; x += 5) {
      final h = (0.2 + r.nextDouble() * 0.8) * size.height * 0.9;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.seed != seed || old.color != color;
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.title, required this.url, required this.look});
  final String title;
  final String url;
  final ResolvedLook look;

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: look.text.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: look.accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(7)),
          child: Text(host.isEmpty ? '?' : host[0].toUpperCase(), style: theme.textTheme.labelMedium?.copyWith(color: look.accent, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title.isEmpty ? host : title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium?.copyWith(color: look.text)),
            if (title.isNotEmpty) Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(color: look.subtle)),
          ]),
        ),
        Icon(PhosphorIcons.arrowUpRight(), size: 14, color: look.subtle),
      ]),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.name, required this.look});
  final String name;
  final ResolvedLook look;

  @override
  Widget build(BuildContext context) {
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 && dot < name.length - 1 ? name.substring(dot + 1).toUpperCase() : 'FILE';
    final icon = switch (ext) {
      'PDF' => PhosphorIcons.filePdf(),
      'DOC' || 'DOCX' || 'ODT' || 'RTF' => PhosphorIcons.fileDoc(),
      'XLS' || 'XLSX' || 'CSV' || 'ODS' => PhosphorIcons.fileXls(),
      'PPT' || 'PPTX' => PhosphorIcons.filePpt(),
      'ZIP' || 'RAR' || '7Z' => PhosphorIcons.fileZip(),
      'TXT' || 'MD' => PhosphorIcons.fileText(),
      _ => PhosphorIcons.file(),
    };
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: look.text.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, size: 22, color: look.accent),
        const SizedBox(width: 8),
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium?.copyWith(color: look.text))),
        const SizedBox(width: 6),
        Text(ext.length > 5 ? ext.substring(0, 5) : ext, style: theme.textTheme.labelSmall?.copyWith(color: look.subtle, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _CardFooter extends StatelessWidget {
  const _CardFooter({required this.view, required this.look, required this.prefs, required this.members, required this.dateStyle, required this.info, required this.pinned});
  final NoteView view;
  final ResolvedLook look;
  final NoteCardPrefs prefs;
  final Map<String, Member> members;
  final String dateStyle;
  final _CardInfo? info;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = view;
    final small = theme.textTheme.labelSmall?.copyWith(color: look.subtle);
    final tags = prefs.showTags ? v.tags : const <String>[];
    final author = prefs.showAvatar ? members[v.note.memberId] : null;
    final files = info == null ? 0 : info!.files.length + info!.images.length + info!.audio.length + info!.videos;
    return Row(children: [
      if (prefs.showDate) Flexible(child: Text(cardDate(context, v.updated, dateStyle), maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
      if (prefs.showDate) const SizedBox(width: 6),
      if (tags.isNotEmpty)
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: look.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
            child: Text(tags.length > 1 ? '${tags.first} +${tags.length - 1}' : tags.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: small?.copyWith(color: look.accent, fontWeight: FontWeight.w600)),
          ),
        ),
      const Spacer(),
      if (v.favorite && !pinned) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(PhosphorIcons.star(PhosphorIconsStyle.fill), size: 12, color: look.accent)),
      if (v.reminder != null && !v.reminderDone) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(PhosphorIcons.bell(), size: 12, color: look.subtle)),
      if (prefs.showAttachments && (files > 0 || v.hasAttachments))
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(PhosphorIcons.paperclip(), size: 12, color: look.subtle),
            if (files > 1) Text('$files', style: small),
          ]),
        ),
      if (author != null) ...[const SizedBox(width: 6), MemberDot(author, size: 20)],
    ]);
  }
}

/// A note as a full-width row: icon tile, title, one line of preview, and a
/// line of date, tag and counts, with the note menu and favourite star on the
/// right. Pinned rows get an accent stripe and a pin. Watches only its own
/// note, so ticking or editing another note doesn't rebuild it.
class NoteRowCard extends ConsumerWidget {
  const NoteRowCard({super.key, required this.id, required this.state, required this.cfg, this.pinned = false, this.selected = false, this.selecting = false, this.open = false});
  final String id;
  final NotesWorkspaceState state;
  final NoteCardConfig cfg;
  final bool pinned;
  final bool selected;
  final bool selecting;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(noteViewByIdProvider(id));
    if (v == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final p = cfg.prefs;
    final hidden = v.isPrivate && !cfg.privatePreviews;
    final info = hidden ? null : _infoOf(v.note);
    final title = v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title;
    var preview = hidden ? '' : notePreview(NoteCard._withoutChecklist(v.note.body, info?.checklist.isNotEmpty ?? false), max: 160);
    if (preview == title) preview = '';
    final accent = v.color != null ? Color(v.color!) : cs.primary;
    final author = p.showAvatar ? ref.watch(noteMembersProvider)[v.note.memberId] : null;
    final small = theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant);
    final checks = info?.checklist ?? const <(String, bool)>[];
    final files = info == null ? 0 : info.files.length + info.images.length + info.audio.length + info.videos;
    final radius = BorderRadius.circular(18);

    final bg = selected
        ? cs.primary.withValues(alpha: 0.16)
        : open
        ? cs.primary.withValues(alpha: 0.10)
        : lookFill(theme, cs.surfaceContainerHigh);

    final meta = Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (p.showDate) Text(cardDate(context, v.updated, cfg.dateStyle), style: small),
      if (p.showTags && v.tags.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
          child: Text(v.tags.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium?.copyWith(color: accent, fontWeight: FontWeight.w600)),
        ),
      if (p.showChecklist && checks.isNotEmpty)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(PhosphorIcons.checkSquare(), size: 15, color: cs.onSurfaceVariant),
          const SizedBox(width: 4),
          Text('${checks.where((c) => c.$2).length}/${checks.length}', style: small),
        ]),
      if (p.showAttachments && files > 0)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(PhosphorIcons.paperclip(), size: 15, color: cs.onSurfaceVariant),
          const SizedBox(width: 3),
          Text('$files', style: small),
        ]),
      if (v.reminder != null && !v.reminderDone) Icon(PhosphorIcons.bell(), size: 15, color: cs.onSurfaceVariant),
      if (v.isPrivate) Icon(PhosphorIcons.eyeSlash(), size: 15, color: cs.onSurfaceVariant),
      if (author != null) MemberDot(author, size: 20),
    ]);

    final tile = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(15)),
      child: selecting
          ? Icon(selected ? PhosphorIcons.checkCircle(PhosphorIconsStyle.fill) : PhosphorIcons.circle(), size: 24, color: selected ? cs.primary : cs.onSurfaceVariant)
          : Icon(v.icon != null ? iconFor(v.icon) : noteTypeIcon(v.type), size: 24, color: accent),
    );

    return Semantics(
      button: true,
      selected: selected || open,
      label: '$title. $preview',
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => selecting ? state.toggleSelect(v.id) : state.openNote(v.id),
          onLongPress: () => state.toggleSelect(v.id),
          onSecondaryTap: () => state.noteMenu(v),
          child: Container(
            decoration: pinned ? BoxDecoration(border: Border(left: BorderSide(color: accent, width: 4))) : null,
            padding: EdgeInsets.fromLTRB(pinned ? 12 : 14, 14, 4, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              tile,
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (hidden) ...[
                    const SizedBox(height: 4),
                    Text(tr(context, 'Hidden from previews', 'Oculta en vistas previas'), maxLines: 1, style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant)),
                  ] else if (preview.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                  if (p.showMeta) ...[const SizedBox(height: 10), meta],
                ]),
              ),
              const SizedBox(width: 4),
              Column(mainAxisSize: MainAxisSize.min, children: [
                if (pinned)
                  _PlainIconButton(icon: PhosphorIcons.pushPin(PhosphorIconsStyle.fill), color: accent, tooltip: tr(context, 'Note actions', 'Acciones de la nota'), onTap: () => state.noteMenu(v))
                else if (!selecting)
                  _PlainIconButton(icon: PhosphorIcons.dotsThreeVertical(PhosphorIconsStyle.bold), color: cs.onSurfaceVariant, tooltip: tr(context, 'Note actions', 'Acciones de la nota'), onTap: () => state.noteMenu(v)),
                const SizedBox(height: 8),
                _PlainIconButton(
                  icon: v.favorite ? PhosphorIcons.star(PhosphorIconsStyle.fill) : PhosphorIcons.star(),
                  color: v.favorite ? accent : cs.onSurfaceVariant,
                  tooltip: v.favorite ? tr(context, 'Remove from favorites', 'Quitar de favoritas') : tr(context, 'Add to favorites', 'Añadir a favoritas'),
                  onTap: () => ref.read(noteActionsProvider).setMeta(v.id, {NoteField.favorite: v.favorite ? null : true}),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A bare icon with a round tap area, for the edge of a note row.
class _PlainIconButton extends StatelessWidget {
  const _PlainIconButton({required this.icon, required this.color, required this.tooltip, required this.onTap});
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: color)),
      ),
    ),
  );
}
