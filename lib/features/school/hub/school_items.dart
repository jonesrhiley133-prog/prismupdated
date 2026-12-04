import 'package:url_launcher/url_launcher.dart';

import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Opens a link someone saved, if it's a web address.
Future<void> openSchoolLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.contains('://') ? url : 'https://$url');
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
    PrismToast.error(
      context,
      message: tr(
        context,
        'That link can’t be opened.',
        'No se puede abrir el enlace.',
      ),
    );
    return;
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Adds or edits a School list item (`school.item`).
Future<void> showItemEditor(
  BuildContext context, {
  required String type,
  required String title,
  String? parentId,
  TrackerRecord? editing,
  ActListStyle style = ActListStyle.text,
  bool withDate = false,
  bool withRange = false,
  bool withUrl = false,
  bool withProgress = false,
  bool withPhotos = false,
  List<(String, String, String)> statuses = const [],
  String? numberLabel,
}) => PrismSheet.showFullScreen(
  context: context,
  builder: (context, scroll) => _ItemEditor(
    type: type,
    sheetTitle: title,
    parentId: parentId,
    editing: editing,
    withDate: withDate || withRange,
    withRange: withRange,
    withUrl: withUrl || style == ActListStyle.media,
    withProgress: withProgress || style == ActListStyle.progress,
    withPhotos: withPhotos || style == ActListStyle.media,
    statuses: statuses,
    numberLabel: numberLabel,
    scroll: scroll,
  ),
);

class _ItemEditor extends ConsumerStatefulWidget {
  const _ItemEditor({
    required this.type,
    required this.sheetTitle,
    this.parentId,
    this.editing,
    required this.withDate,
    required this.withRange,
    required this.withUrl,
    required this.withProgress,
    required this.withPhotos,
    required this.statuses,
    this.numberLabel,
    this.scroll,
  });
  final String type;
  final String sheetTitle;
  final String? parentId;
  final TrackerRecord? editing;
  final bool withDate;
  final bool withRange;
  final bool withUrl;
  final bool withProgress;
  final bool withPhotos;
  final List<(String, String, String)> statuses;
  final String? numberLabel;
  final ScrollController? scroll;

  @override
  ConsumerState<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends ConsumerState<_ItemEditor> {
  late final TrackerRecord? _e = widget.editing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _body = TextEditingController(text: _e?.body ?? '');
  late final _url = TextEditingController(text: _e?.str('url') ?? '');
  late final _number = TextEditingController(
    text: _e?.number('amount') == null ? '' : fmtNumber(_e!.number('amount')!),
  );
  late DateTime? _at = _e?.occurredAt;
  late DateTime? _until = _e?.endedAt;
  late double _progress = _e?.number('progress') ?? 0;
  late List<String> _photos = _e?.strings('photos') ?? [];
  late String? _status =
      _e?.str('status') ??
      (widget.statuses.isEmpty ? null : widget.statuses.first.$1);

  @override
  void dispose() {
    for (final c in [_title, _body, _url, _number]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final fields = <String, Object?>{
      'url': widget.withUrl && _url.text.trim().isNotEmpty
          ? _url.text.trim()
          : null,
      'progress': widget.withProgress ? _progress.roundToDouble() : null,
      'photos': widget.withPhotos && _photos.isNotEmpty ? _photos : null,
      'status': _status,
      'amount': widget.numberLabel == null
          ? null
          : double.tryParse(_number.text.trim().replaceAll(',', '.')),
    };
    final e = _e;
    if (e == null) {
      await ref
          .read(schoolActionsProvider)
          .addItem(
            widget.type,
            _title.text.trim(),
            parentId: widget.parentId,
            at: _at,
            until: widget.withRange ? _until : null,
            fields: {
              for (final x in fields.entries)
                if (x.value != null) x.key: x.value,
            },
          )
          .then((r) async {
            if (_body.text.trim().isNotEmpty) {
              await ref
                  .read(trackerNotifierProvider.notifier)
                  .save(r.copyWith(body: _body.text));
            }
          });
    } else {
      await ref
          .read(trackerNotifierProvider.notifier)
          .save(
            e
                .copyWith(
                  title: _title.text.trim(),
                  body: _body.text,
                  occurredAt: _at,
                  endedAt: widget.withRange ? _until : e.endedAt,
                )
                .withFields(fields),
          );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _title,
      builder: (context, _) => TrackerEditorScaffold(
        title: widget.sheetTitle,
        canSave: _title.text.trim().isNotEmpty,
        onSave: _save,
        scrollController: widget.scroll,
        children: [
          PrismTextField(
            controller: _title,
            labelText: tr(context, 'Name', 'Nombre'),
            autofocus: _e == null,
          ),
          if (widget.statuses.isNotEmpty) ...[
            TrackerLabel(tr(context, 'Status', 'Estado')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es) in widget.statuses)
                  PrismChip(
                    label: tr(context, en, es),
                    selected: _status == k,
                    onTap: () => setState(() => _status = k),
                  ),
              ],
            ),
          ],
          if (widget.withDate) ...[
            TrackerLabel(
              widget.withRange
                  ? tr(context, 'Dates', 'Fechas')
                  : tr(context, 'Date', 'Fecha'),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: _at == null
                      ? tr(context, 'Pick a date', 'Elegir fecha')
                      : fmtDay(context, _at!),
                  icon: AppIcons.calendarToday,
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final x = await pickDay(context, initial: _at);
                    if (x != null) setState(() => _at = x);
                  },
                ),
                if (widget.withRange)
                  PrismButton(
                    label: _until == null
                        ? tr(context, 'Until… (optional)', 'Hasta… (opcional)')
                        : fmtDay(context, _until!),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final x = await pickDay(
                        context,
                        initial: _until ?? _at,
                        first: _at,
                      );
                      if (x != null) setState(() => _until = x);
                    },
                  ),
                if (_at != null)
                  PrismButton(
                    label: tr(context, 'Clear', 'Quitar'),
                    density: PrismControlDensity.compact,
                    onPressed: () => setState(() {
                      _at = null;
                      _until = null;
                    }),
                  ),
              ],
            ),
          ],
          if (widget.withProgress) ...[
            TrackerLabel(
              tr(
                context,
                'Progress: ${_progress.round()}%',
                'Progreso: ${_progress.round()}%',
              ),
            ),
            Slider(
              value: _progress,
              max: 100,
              divisions: 20,
              label: '${_progress.round()}%',
              onChanged: (v) => setState(() => _progress = v),
            ),
          ],
          if (widget.numberLabel != null) ...[
            const SizedBox(height: 12),
            PrismTextField(
              controller: _number,
              labelText: widget.numberLabel,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
          if (widget.withUrl) ...[
            const SizedBox(height: 12),
            PrismTextField(
              controller: _url,
              labelText: tr(context, 'Link (optional)', 'Enlace (opcional)'),
              keyboardType: TextInputType.url,
            ),
          ],
          if (widget.withPhotos) ...[
            TrackerLabel(
              tr(context, 'Photos', 'Fotos'),
              trailing: PrismButton(
                label: tr(context, 'Add', 'Añadir'),
                icon: AppIcons.add,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final ids = await PrismMedia.pickImages(ref);
                  if (ids.isNotEmpty) {
                    setState(() => _photos = [..._photos, ...ids]);
                  }
                },
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in _photos)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: PrismMediaView(id: id, width: 90, height: 90),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          tooltip: tr(context, 'Remove', 'Quitar'),
                          icon: Icon(AppIcons.close, size: 16),
                          onPressed: () => setState(
                            () => _photos = [..._photos]..remove(id),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          PrismTextField(
            controller: _body,
            labelText: tr(context, 'Notes', 'Notas'),
            maxLines: 5,
          ),
          if (_e != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: PrismButton(
                label: tr(context, 'Delete', 'Eliminar'),
                icon: AppIcons.delete,
                tone: PrismButtonTone.destructive,
                onPressed: () async {
                  final ok = await confirmSchool(
                    context,
                    tr(
                      context,
                      'Delete “${_e.title}”?',
                      '¿Eliminar “${_e.title}”?',
                    ),
                  );
                  if (!ok) return;
                  await ref
                      .read(trackerNotifierProvider.notifier)
                      .delete(_e.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// A list of School items of one [type] under [parentId], in the given
/// [style]. Used by activity profiles, class pages and School Life.
class SchoolItemList extends ConsumerWidget {
  const SchoolItemList({
    super.key,
    required this.type,
    required this.title,
    this.parentId,
    this.style = ActListStyle.text,
    this.emptyText,
    this.withDate = false,
    this.withRange = false,
    this.withUrl = false,
    this.statuses = const [],
    this.numberLabel,
    this.routine = false,
    this.header = true,
  });
  final String type;
  final String title;
  final String? parentId;
  final ActListStyle style;
  final String? emptyText;
  final bool withDate;
  final bool withRange;
  final bool withUrl;
  final List<(String, String, String)> statuses;
  final String? numberLabel;

  /// Daily checklist that resets each morning.
  final bool routine;
  final bool header;

  void _edit(BuildContext context, [TrackerRecord? r]) => showItemEditor(
    context,
    type: type,
    title: r == null ? tr(context, 'Add to $title', 'Añadir a $title') : title,
    parentId: parentId,
    editing: r,
    style: style,
    withDate: withDate,
    withRange: withRange,
    withUrl: withUrl,
    statuses: statuses,
    numberLabel: numberLabel,
  );

  String _meta(BuildContext context, TrackerRecord i) {
    final at = i.occurredAt, until = i.endedAt;
    final st = statuses.where((s) => s.$1 == i.str('status')).firstOrNull;
    return [
      if (at != null)
        until != null && dayOnly(until) != dayOnly(at)
            ? '${fmtDay(context, at)} – ${fmtDay(context, until)}'
            : fmtDay(context, at),
      if (i.str('status') != null)
        st == null ? i.str('status')! : tr(context, st.$2, st.$3),
      if (i.number('amount') != null && numberLabel != null)
        '$numberLabel: ${fmtNumber(i.number('amount')!)}',
      ?i.body?.split('\n').first,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(schoolDataProvider).itemsOf(parentId, type);
    final now = DateTime.now();
    final today = dayOnly(now).toIso8601String();
    final actions = ref.read(schoolActionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header)
          TrackerLabel(
            title,
            trailing: PrismButton(
              label: tr(context, 'Add', 'Añadir'),
              icon: AppIcons.add,
              density: PrismControlDensity.compact,
              onPressed: () => _edit(context),
            ),
          ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              emptyText ?? tr(context, 'Nothing here yet.', 'Aún no hay nada.'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (style == ActListStyle.media && items.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in items)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _edit(context, i),
                  child: SizedBox(
                    width: 110,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: i.strings('photos').isNotEmpty
                              ? PrismMediaView(
                                  id: i.strings('photos').first,
                                  width: 110,
                                  height: 90,
                                )
                              : Container(
                                  width: 110,
                                  height: 90,
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: Icon(
                                    i.str('url') != null
                                        ? PhosphorIcons.link()
                                        : PhosphorIcons.file(),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          i.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium,
                        ),
                        if (i.str('url') != null)
                          InkWell(
                            onTap: () => openSchoolLink(context, i.str('url')!),
                            child: Text(
                              tr(context, 'Open link', 'Abrir enlace'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          )
        else
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: PrismSurface(
                padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
                onTap: () => _edit(context, i),
                child: Row(
                  children: [
                    if (style == ActListStyle.checklist)
                      Checkbox(
                        value: routine
                            ? i.str('doneOn') == today
                            : i.flag('done'),
                        onChanged: (_) => routine
                            ? actions.toggleRoutine(i, now)
                            : actions.toggleItem(i),
                      )
                    else
                      const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              decoration:
                                  style == ActListStyle.checklist &&
                                      !routine &&
                                      i.flag('done')
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (style == ActListStyle.progress) ...[
                            const SizedBox(height: 4),
                            SchoolBar(
                              value: (i.number('progress') ?? 0) / 100,
                              height: 6,
                            ),
                          ],
                          if (_meta(context, i).isNotEmpty)
                            Text(
                              _meta(context, i),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    if (style == ActListStyle.progress)
                      Text(
                        '${(i.number('progress') ?? 0).round()}%',
                        style: theme.textTheme.labelMedium,
                      ),
                    if (i.str('url') != null)
                      IconButton(
                        tooltip: tr(context, 'Open link', 'Abrir enlace'),
                        icon: Icon(PhosphorIcons.arrowSquareOut(), size: 18),
                        onPressed: () => openSchoolLink(context, i.str('url')!),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
