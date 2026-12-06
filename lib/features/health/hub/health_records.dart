import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:prism_plurality/features/finance/hub/finance_charts.dart' show FinLineChart;
import 'package:prism_plurality/features/health/health_widgets.dart';
import 'package:prism_plurality/features/health/hub/health_hub_data.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart' show PrismCropSpec;
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String measureTypeLabel(String t, bool es) => switch (t) {
  MeasureType.temperature => es ? 'Temperatura' : 'Temperature',
  MeasureType.heartRate => es ? 'Pulso' : 'Heart rate',
  MeasureType.bloodPressure => es ? 'Tensión arterial' : 'Blood pressure',
  MeasureType.oxygen => es ? 'Oxígeno en sangre' : 'Blood oxygen',
  MeasureType.respiratory => es ? 'Respiración' : 'Breathing rate',
  MeasureType.weight => es ? 'Peso' : 'Weight',
  MeasureType.glucose => es ? 'Glucosa' : 'Blood glucose',
  _ => es ? 'Personalizada' : 'Custom',
};

IconData measureTypeIcon(String t) => switch (t) {
  MeasureType.temperature => PhosphorIcons.thermometer(),
  MeasureType.heartRate => PhosphorIcons.heartbeat(),
  MeasureType.bloodPressure => PhosphorIcons.gauge(),
  MeasureType.oxygen => PhosphorIcons.drop(),
  MeasureType.respiratory => PhosphorIcons.wind(),
  MeasureType.weight => PhosphorIcons.scales(),
  MeasureType.glucose => PhosphorIcons.testTube(),
  _ => PhosphorIcons.ruler(),
};

String docKindLabel(String k, bool es) => switch (k) {
  DocKind.image => es ? 'Foto' : 'Photo',
  DocKind.pdf => 'PDF',
  DocKind.summary => es ? 'Resumen de visita' : 'Visit summary',
  DocKind.lab => es ? 'Resultados' : 'Lab results',
  DocKind.letter => es ? 'Carta' : 'Letter',
  DocKind.instructions => es ? 'Indicaciones' : 'Instructions',
  DocKind.referral => es ? 'Derivación' : 'Referral',
  DocKind.audio => es ? 'Nota de voz' : 'Voice note',
  _ => es ? 'Nota' : 'Note',
};

IconData docKindIcon(String k) => switch (k) {
  DocKind.image => PhosphorIcons.image(),
  DocKind.pdf => PhosphorIcons.filePdf(),
  DocKind.summary => PhosphorIcons.clipboardText(),
  DocKind.lab => PhosphorIcons.testTube(),
  DocKind.letter => PhosphorIcons.envelopeSimple(),
  DocKind.instructions => PhosphorIcons.listChecks(),
  DocKind.referral => PhosphorIcons.arrowSquareOut(),
  DocKind.audio => PhosphorIcons.microphone(),
  _ => PhosphorIcons.note(),
};

/// "Scan": photograph a paper (results, a label, a letter) into Documents.
Future<void> scanHealthDocument(BuildContext context, WidgetRef ref) async {
  final es = healthEs(context);
  final id = await PrismMedia.pickImage(ref, camera: true, spec: PrismCropSpec.free);
  if (id == null) return;
  final rec = await ref.read(healthHubActionsProvider).saveDoc(
    title: es ? 'Escaneo ${DateFormat.yMMMd(context.dateLocale).format(DateTime.now())}' : 'Scan ${DateFormat.yMMMd(context.dateLocale).format(DateTime.now())}',
    fields: {'kind': DocKind.image, 'media': id},
  );
  if (context.mounted) await showDocEditor(context, existing: HealthDoc(rec));
}

/// "Voice": record a spoken note into Documents.
Future<void> recordHealthVoiceNote(BuildContext context, WidgetRef ref) async {
  final es = healthEs(context);
  final id = await PrismMedia.recordAudio(context);
  if (id == null) return;
  await ref.read(healthHubActionsProvider).saveDoc(
    title: es ? 'Nota de voz ${DateFormat.MMMd(context.dateLocale).add_jm().format(DateTime.now())}' : 'Voice note ${DateFormat.MMMd(context.dateLocale).add_jm().format(DateTime.now())}',
    fields: {'kind': DocKind.audio, 'media': id},
  );
  if (context.mounted) PrismToast.success(context, message: es ? 'Nota de voz guardada en Documentos' : 'Voice note saved to Documents');
}

// ───────────────────────────── Vitals & files section ─────────────────────────────

/// The Vitals & Files section: measurements journal, documents and
/// conditions.
class HealthRecordsPage extends ConsumerWidget {
  const HealthRecordsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(measurementsProvider);
    final latest = latestMeasurements(all);
    final docs = ref.watch(healthDocsProvider);
    final conds = ref.watch(healthConditionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HubCard(
          title: es ? 'Constantes' : 'Vitals',
          icon: PhosphorIcons.heartbeat(),
          trailing: IconButton(tooltip: es ? 'Añadir medida' : 'Add measurement', icon: Icon(PhosphorIcons.plusCircle(), color: cs.primary), onPressed: () => showMeasureEditor(context)),
          child: latest.isEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(es ? 'Anota temperatura, pulso, tensión y más.' : 'Record temperature, heart rate, blood pressure and more.', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    HubDashedButton(label: es ? 'Añadir medida' : 'Add measurement', icon: PhosphorIcons.plus(), onTap: () => showMeasureEditor(context)),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth > 560 ? 3 : 2;
                    final w = (c.maxWidth - 10 * (cols - 1)) / cols;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final e in latest.entries)
                          SizedBox(
                            width: w,
                            child: _VitalTile(
                              latest: e.value,
                              history: [for (final m in all) if ((m.type == MeasureType.custom ? 'custom:${m.label}' : m.type) == e.key) m],
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: es ? 'Documentos' : 'Documents',
          icon: PhosphorIcons.files(),
          onOpen: () => showDocsPage(context),
          openLabel: es ? 'Ver todo' : 'View All',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in docs.take(4)) _DocRow(doc: d),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PrismButton(label: es ? 'Nuevo' : 'New', icon: PhosphorIcons.plus(), density: PrismControlDensity.compact, onPressed: () => showDocEditor(context)),
                  PrismButton(label: es ? 'Escanear' : 'Scan', icon: PhosphorIcons.scan(), density: PrismControlDensity.compact, onPressed: () => scanHealthDocument(context, ref)),
                  PrismButton(label: es ? 'Voz' : 'Voice', icon: PhosphorIcons.microphone(), density: PrismControlDensity.compact, onPressed: () => recordHealthVoiceNote(context, ref)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HubCard(
          title: es ? 'Condiciones' : 'Conditions',
          icon: PhosphorIcons.folderPlus(),
          onOpen: () => showConditionsPage(context),
          openLabel: es ? 'Gestionar' : 'Manage',
          child: conds.isEmpty
              ? Text(es ? 'Diagnosticadas u observadas, siempre separadas.' : 'Diagnosed or observed, always kept apart.', style: theme.textTheme.bodySmall)
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final c in conds) HubPill(c.name, icon: c.diagnosed ? PhosphorIcons.sealCheck() : PhosphorIcons.eye(), onTap: () => showConditionEditor(context, existing: c))],
                ),
        ),
      ],
    );
  }
}

class _VitalTile extends StatelessWidget {
  const _VitalTile({required this.latest, required this.history});
  final Measurement latest;
  final List<Measurement> history;

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final pts = [for (final m in history.take(10).toList().reversed) ((m.value ?? 0) * 10).round()];
    return HubInset(
      onTap: () => showMeasureHistory(context, latest.type, latest.type == MeasureType.custom ? latest.label : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(measureTypeIcon(latest.type), size: 20, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(latest.type == MeasureType.custom ? latest.label : measureTypeLabel(latest.type, es), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium)),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(latest.display, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          Text(DateFormat.MMMd(context.dateLocale).add_jm().format(latest.at), style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
          if (pts.length > 1) ...[const SizedBox(height: 4), FinLineChart(points: pts, color: cs.primary, semanticSummary: latest.display, height: 28)],
        ],
      ),
    );
  }
}

Future<void> showMeasureHistory(BuildContext context, String type, String? label) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(
    builder: (ctx, ref, _) {
      final es = healthEs(ctx);
      final list = [for (final m in ref.watch(measurementsProvider)) if (m.type == type && (label == null || m.label == label)) m];
      return SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              children: [
                Expanded(child: Text(label ?? measureTypeLabel(type, es), style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(tooltip: es ? 'Añadir' : 'Add', icon: Icon(PhosphorIcons.plusCircle()), onPressed: () => showMeasureEditor(ctx, type: type, label: label)),
              ],
            ),
            if (list.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: FinLineChart(points: [for (final m in list.reversed) ((m.value ?? 0) * 10).round()], color: Theme.of(ctx).colorScheme.primary, semanticSummary: list.map((m) => m.display).join(', '), height: 120),
              ),
            for (final m in list)
              PrismListRow(
                title: Text(m.display),
                subtitle: Text([DateFormat.yMMMd(ctx.dateLocale).add_jm().format(m.at), ?m.context, ?m.device, ?m.note].join(' · ')),
                onTap: () => showMeasureEditor(ctx, existing: m),
              ),
          ],
        ),
      );
    },
  ),
);

Future<void> showMeasureEditor(BuildContext context, {Measurement? existing, String? type, String? label}) => PrismSheet.show<void>(
  context: context,
  title: existing == null ? (healthEs(context) ? 'Nueva medida' : 'New measurement') : (healthEs(context) ? 'Editar medida' : 'Edit measurement'),
  builder: (ctx) => _MeasureForm(existing: existing, type: type, label: label),
);

class _MeasureForm extends ConsumerStatefulWidget {
  const _MeasureForm({this.existing, this.type, this.label});
  final Measurement? existing;
  final String? type;
  final String? label;
  @override
  ConsumerState<_MeasureForm> createState() => _MeasureFormState();
}

class _MeasureFormState extends ConsumerState<_MeasureForm> {
  late String _type = widget.existing?.type ?? widget.type ?? MeasureType.temperature;
  late final _label = TextEditingController(text: widget.existing?.label ?? widget.label ?? '');
  late final _value = TextEditingController(text: widget.existing?.value == null ? '' : _n(widget.existing!.value!));
  late final _value2 = TextEditingController(text: widget.existing?.value2 == null ? '' : _n(widget.existing!.value2!));
  late final _unit = TextEditingController(text: widget.existing?.unit ?? MeasureType.defaultUnit(_type));
  late final _context = TextEditingController(text: widget.existing?.context ?? '');
  late final _device = TextEditingController(text: widget.existing?.device ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late DateTime _at = widget.existing?.at ?? DateTime.now();

  @override
  void dispose() {
    for (final c in [_label, _value, _value2, _unit, _context, _device, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in MeasureType.values)
                PrismChip(
                  label: measureTypeLabel(t, es),
                  avatar: Icon(measureTypeIcon(t), size: 14),
                  selected: _type == t,
                  onTap: () => setState(() {
                    _type = t;
                    _unit.text = MeasureType.defaultUnit(t);
                  }),
                ),
            ],
          ),
          if (_type == MeasureType.custom) ...[HealthFormLabel(es ? 'Qué mides' : 'What you’re measuring'), PrismTextField(controller: _label)],
          HealthFormLabel(es ? 'Valor' : 'Value'),
          Row(
            children: [
              Expanded(child: PrismTextField(controller: _value, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), hintText: _type == MeasureType.bloodPressure ? (es ? 'Sistólica' : 'Systolic') : null)),
              if (_type == MeasureType.bloodPressure) ...[
                const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('/')),
                Expanded(child: PrismTextField(controller: _value2, keyboardType: const TextInputType.numberWithOptions(decimal: true), hintText: es ? 'Diastólica' : 'Diastolic')),
              ],
              const SizedBox(width: 8),
              SizedBox(width: 90, child: PrismTextField(controller: _unit, hintText: es ? 'Unidad' : 'Unit')),
            ],
          ),
          HealthFormLabel(es ? 'Cuándo' : 'When'),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: DateFormat.yMMMd(context.dateLocale).add_jm().format(_at),
              icon: PhosphorIcons.clock(),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final d = await showPrismDatePicker(context: context, initialDate: _at, firstDate: DateTime(2000), lastDate: DateTime.now());
                if (d == null || !context.mounted) return;
                final t = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
                setState(() => _at = DateTime(d.year, d.month, d.day, t?.hour ?? _at.hour, t?.minute ?? _at.minute));
              },
            ),
          ),
          HealthFormLabel(es ? 'Contexto' : 'Context', optional: true),
          PrismTextField(controller: _context, hintText: es ? 'p. ej. al despertar, tras caminar' : 'e.g. on waking, after a walk'),
          HealthFormLabel(es ? 'Dispositivo' : 'Device', optional: true),
          PrismTextField(controller: _device),
          HealthFormLabel(es ? 'Nota' : 'Note', optional: true),
          PrismTextField(controller: _note, minLines: 1, maxLines: 3),
          const SizedBox(height: 14),
          Row(
            children: [
              if (widget.existing != null) ...[
                PrismButton(
                  label: es ? 'Eliminar' : 'Delete',
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    await ref.read(healthHubActionsProvider).deleteRecord(widget.existing!.record);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: PrismButton(
                  label: es ? 'Guardar' : 'Save',
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  onPressed: () async {
                    final v = _d(_value);
                    if (v == null) return;
                    await ref.read(healthHubActionsProvider).saveMeasurement(
                      editing: widget.existing?.record,
                      type: _type,
                      label: _type == MeasureType.custom ? (_label.text.trim().isEmpty ? (es ? 'Medida' : 'Measurement') : _label.text.trim()) : measureTypeLabel(_type, es),
                      value: v,
                      value2: _type == MeasureType.bloodPressure ? _d(_value2) : null,
                      unit: _unit.text.trim(),
                      at: _at,
                      context: _context.text.trim().isEmpty ? null : _context.text.trim(),
                      device: _device.text.trim().isEmpty ? null : _device.text.trim(),
                      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

// ───────────────────────────── Documents ─────────────────────────────

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc});
  final HealthDoc doc;
  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: HubInset(
        onTap: () => showDocEditor(context, existing: doc),
        child: Row(
          children: [
            if (doc.media != null && doc.kind == DocKind.image)
              ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 40, height: 40, child: PrismMediaView(id: doc.media!)))
            else
              HubIconBadge(docKindIcon(doc.kind), size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                  Text([docKindLabel(doc.kind, es), DateFormat.yMMMd(context.dateLocale).format(doc.at), ?doc.folder, ...doc.tags.map((t) => '#$t')].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (doc.favorite) Icon(PhosphorIcons.star(PhosphorIconsStyle.fill), size: 16, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

/// The documents organizer: folders, tags, kinds and search.
Future<void> showDocsPage(BuildContext context) => PrismSheet.showFullScreen<void>(context: context, builder: (ctx, scroll) => _DocsPage(scroll: scroll));

class _DocsPage extends ConsumerStatefulWidget {
  const _DocsPage({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_DocsPage> createState() => _DocsPageState();
}

class _DocsPageState extends ConsumerState<_DocsPage> {
  final _q = TextEditingController();
  String? _kind;
  String? _folder;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final theme = Theme.of(context);
    final all = ref.watch(healthDocsProvider);
    final folders = {for (final d in all) ?d.folder}.toList()..sort();
    final q = _q.text.trim().toLowerCase();
    final shown = [
      for (final d in all)
        if ((_kind == null || d.kind == _kind) &&
            (_folder == null || d.folder == _folder) &&
            (q.isEmpty || d.title.toLowerCase().contains(q) || (d.text ?? '').toLowerCase().contains(q) || d.tags.any((t) => t.toLowerCase().contains(q))))
          d,
    ]..sort((a, b) => a.favorite == b.favorite ? b.at.compareTo(a.at) : (a.favorite ? -1 : 1));
    return SafeArea(
      child: ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(child: Text(es ? 'Documentos' : 'Documents', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              IconButton(tooltip: es ? 'Escanear' : 'Scan', icon: Icon(PhosphorIcons.scan()), onPressed: () => scanHealthDocument(context, ref)),
              IconButton(tooltip: es ? 'Nuevo' : 'New', icon: Icon(PhosphorIcons.plusCircle()), onPressed: () => showDocEditor(context)),
            ],
          ),
          HubSearchField(controller: _q, hint: es ? 'Buscar documentos' : 'Search documents', onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(padding: const EdgeInsets.only(right: 6), child: PrismChip(label: es ? 'Todos' : 'All', selected: _kind == null, onTap: () => setState(() => _kind = null))),
                for (final k in DocKind.values)
                  Padding(padding: const EdgeInsets.only(right: 6), child: PrismChip(label: docKindLabel(k, es), avatar: Icon(docKindIcon(k), size: 14), selected: _kind == k, onTap: () => setState(() => _kind = _kind == k ? null : k))),
              ],
            ),
          ),
          if (folders.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final f in folders) HubPill(f, icon: PhosphorIcons.folder(), onTap: () => setState(() => _folder = _folder == f ? null : f), color: _folder == f ? theme.colorScheme.primaryContainer : null)],
            ),
          ],
          const SizedBox(height: 10),
          if (shown.isEmpty) Text(es ? 'Nada aquí todavía.' : 'Nothing here yet.', style: theme.textTheme.bodyMedium),
          for (final d in shown) _DocRow(doc: d),
        ],
      ),
    );
  }
}

Future<void> showDocEditor(BuildContext context, {HealthDoc? existing}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _DocEditor(scroll: scroll, existing: existing),
);

class _DocEditor extends ConsumerStatefulWidget {
  const _DocEditor({required this.scroll, this.existing});
  final ScrollController scroll;
  final HealthDoc? existing;
  @override
  ConsumerState<_DocEditor> createState() => _DocEditorState();
}

class _DocEditorState extends ConsumerState<_DocEditor> {
  HealthDoc? get _e => widget.existing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _text = TextEditingController(text: _e?.text ?? '');
  late final _folder = TextEditingController(text: _e?.folder ?? '');
  late final _tags = TextEditingController(text: _e?.tags.join(', ') ?? '');
  late String _kind = _e?.kind ?? DocKind.note;
  late String? _media = _e?.media;
  late bool _fav = _e?.favorite ?? false;
  late String? _appt = _e?.apptId;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _text, _folder, _tags]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    await ref.read(healthHubActionsProvider).saveDoc(
      editing: _e?.record,
      title: _title.text,
      text: _text.text.trim().isEmpty ? null : _text.text.trim(),
      fields: {
        'kind': _kind,
        'media': _media,
        'folder': _folder.text.trim().isEmpty ? null : _folder.text.trim(),
        'tags': [for (final t in _tags.text.split(',')) if (t.trim().isNotEmpty) t.trim()],
        'favorite': _fav,
        'apptId': _appt,
      },
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    final appts = ref.watch(appointmentsProvider);
    return SafeArea(
      child: Column(
        children: [
          HealthSheetBar(title: _e == null ? (es ? 'Nuevo documento' : 'New document') : (es ? 'Documento' : 'Document'), canSave: _title.text.trim().isNotEmpty && !_saving, onSave: _save),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
              children: [
                HealthFormLabel(es ? 'Título' : 'Title', top: 8),
                PrismTextField(controller: _title, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
                HealthFormLabel(es ? 'Tipo' : 'Kind'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final k in DocKind.values) PrismChip(label: docKindLabel(k, es), avatar: Icon(docKindIcon(k), size: 14), selected: _kind == k, onTap: () => setState(() => _kind = k))],
                ),
                if (_media != null && _kind == DocKind.audio) ...[const SizedBox(height: 12), _VoicePlayer(id: _media!)],
                if (_media != null && _kind != DocKind.audio) ...[
                  const SizedBox(height: 12),
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: AspectRatio(aspectRatio: 4 / 3, child: PrismMediaView(id: _media!))),
                  Row(
                    children: [
                      PrismButton(
                        label: es ? 'Recortar' : 'Crop',
                        icon: PhosphorIcons.crop(),
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          final id = await PrismMedia.recropImage(ref, _media!, spec: PrismCropSpec.free);
                          if (id != null) setState(() => _media = id);
                        },
                      ),
                      const SizedBox(width: 8),
                      PrismButton(label: es ? 'Quitar' : 'Remove', density: PrismControlDensity.compact, onPressed: () => setState(() => _media = null)),
                    ],
                  ),
                ] else if (_media == null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      PrismButton(
                        label: es ? 'Añadir foto' : 'Add photo',
                        icon: PhosphorIcons.image(),
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          final id = await PrismMedia.pickImage(ref, spec: PrismCropSpec.free);
                          if (id != null) setState(() => _media = id);
                        },
                      ),
                      PrismButton(
                        label: es ? 'Grabar voz' : 'Record voice',
                        icon: PhosphorIcons.microphone(),
                        density: PrismControlDensity.compact,
                        onPressed: () async {
                          final id = await PrismMedia.recordAudio(context);
                          if (id != null) setState(() {
                            _media = id;
                            _kind = DocKind.audio;
                          });
                        },
                      ),
                    ],
                  ),
                ],
                HealthFormLabel(es ? 'Texto' : 'Text', optional: true),
                PrismTextField(controller: _text, minLines: 4, maxLines: 14, textCapitalization: TextCapitalization.sentences),
                HealthFormLabel(es ? 'Carpeta' : 'Folder', optional: true),
                PrismTextField(controller: _folder, hintText: es ? 'p. ej. Análisis' : 'e.g. Bloodwork'),
                HealthFormLabel(es ? 'Etiquetas' : 'Tags', optional: true),
                PrismTextField(controller: _tags, hintText: es ? 'separadas por comas' : 'separated by commas'),
                if (appts.isNotEmpty) ...[
                  HealthFormLabel(es ? 'Cita relacionada' : 'Related appointment', optional: true),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final a in appts.take(12)) PrismChip(label: '${a.title} · ${DateFormat.MMMd(context.dateLocale).format(a.start)}', selected: _appt == a.id, onTap: () => setState(() => _appt = _appt == a.id ? null : a.id))],
                  ),
                ],
                const SizedBox(height: 8),
                PrismSwitchRow(title: es ? 'Favorito' : 'Favourite', value: _fav, onChanged: (v) => setState(() => _fav = v)),
                if (_e != null)
                  PrismButton(
                    label: es ? 'Eliminar documento' : 'Delete document',
                    icon: PhosphorIcons.trash(),
                    tone: PrismButtonTone.destructive,
                    onPressed: () async {
                      final ok = await PrismDialog.confirm(context: context, title: es ? '¿Eliminar?' : 'Delete?', confirmLabel: es ? 'Eliminar' : 'Delete', cancelLabel: es ? 'Cancelar' : 'Cancel', destructive: true);
                      if (!ok) return;
                      await ref.read(healthHubActionsProvider).deleteRecord(_e!.record);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VoicePlayer extends StatefulWidget {
  const _VoicePlayer({required this.id});
  final String id;
  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  AudioPlayer? _p;
  bool _playing = false;

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _p?.pause();
      setState(() => _playing = false);
      return;
    }
    final path = await PrismMedia.audioPath(widget.id);
    if (path == null) return;
    _p ??= AudioPlayer();
    await _p!.setFilePath(path);
    setState(() => _playing = true);
    await _p!.play();
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return HubInset(
      onTap: _toggle,
      child: Row(
        children: [
          Icon(_playing ? PhosphorIcons.pause() : PhosphorIcons.play(), color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Text(_playing ? (es ? 'Reproduciendo…' : 'Playing…') : (es ? 'Escuchar nota de voz' : 'Play voice note')),
        ],
      ),
    );
  }
}

// ───────────────────────────── Conditions ─────────────────────────────

String conditionSourceLabel(String s, bool es) => s == ConditionSource.diagnosed ? (es ? 'Diagnosticada' : 'Diagnosed') : (es ? 'Observada / sospechada' : 'Observed / suspected');

/// Conditions, kept as two clearly separate lists: diagnosed by a
/// clinician, and observed or suspected by the system.
Future<void> showConditionsPage(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => Consumer(
    builder: (ctx, ref, _) {
      final es = healthEs(ctx);
      final theme = Theme.of(ctx);
      final all = ref.watch(healthConditionsProvider);
      Widget group(String title, List<HealthCondition> list) => HubCard(
        title: title,
        child: list.isEmpty
            ? Text(es ? 'Ninguna.' : 'None.', style: theme.textTheme.bodySmall)
            : Column(
                children: [
                  for (final c in list)
                    PrismListRow(
                      dense: true,
                      title: Text(c.name, style: TextStyle(decoration: c.active ? null : TextDecoration.lineThrough)),
                      subtitle: Text([if (c.diagnosedBy != null) c.diagnosedBy!, if (c.since != null) '${es ? 'desde' : 'since'} ${DateFormat.yMMM(ctx.dateLocale).format(c.since!)}', if (!c.active) es ? 'inactiva' : 'inactive'].join(' · ')),
                      showChevron: true,
                      onTap: () => showConditionEditor(ctx, existing: c),
                    ),
                ],
              ),
      );
      return SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              children: [
                Expanded(child: Text(es ? 'Condiciones' : 'Conditions', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(tooltip: es ? 'Añadir' : 'Add', icon: Icon(PhosphorIcons.plusCircle()), onPressed: () => showConditionEditor(ctx)),
              ],
            ),
            const SizedBox(height: 8),
            group(es ? 'Diagnosticadas' : 'Diagnosed', [for (final c in all) if (c.diagnosed) c]),
            const SizedBox(height: 12),
            group(es ? 'Observadas o sospechadas' : 'Observed or suspected', [for (final c in all) if (!c.diagnosed) c]),
            const SizedBox(height: 8),
            Text(
              es ? 'Las observadas son notas del sistema, no diagnósticos.' : 'Observed entries are the system’s own notes, not diagnoses.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      );
    },
  ),
);

Future<void> showConditionEditor(BuildContext context, {HealthCondition? existing}) => PrismSheet.show<void>(
  context: context,
  title: existing == null ? (healthEs(context) ? 'Nueva condición' : 'New condition') : existing.name,
  builder: (ctx) => _ConditionForm(existing: existing),
);

class _ConditionForm extends ConsumerStatefulWidget {
  const _ConditionForm({this.existing});
  final HealthCondition? existing;
  @override
  ConsumerState<_ConditionForm> createState() => _ConditionFormState();
}

class _ConditionFormState extends ConsumerState<_ConditionForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _by = TextEditingController(text: widget.existing?.diagnosedBy ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late String _source = widget.existing?.source ?? ConditionSource.observed;
  late bool _active = widget.existing?.active ?? true;
  late DateTime? _since = widget.existing?.since;

  @override
  void dispose() {
    for (final c in [_name, _by, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = healthEs(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HealthFormLabel(es ? 'Nombre' : 'Name', top: 0),
          PrismTextField(controller: _name, textCapitalization: TextCapitalization.sentences),
          HealthFormLabel(es ? 'Origen' : 'Source'),
          Wrap(
            spacing: 6,
            children: [for (final s in [ConditionSource.diagnosed, ConditionSource.observed]) PrismChip(label: conditionSourceLabel(s, es), selected: _source == s, onTap: () => setState(() => _source = s))],
          ),
          if (_source == ConditionSource.diagnosed) ...[HealthFormLabel(es ? 'Diagnosticada por' : 'Diagnosed by', optional: true), PrismTextField(controller: _by)],
          HealthFormLabel(es ? 'Desde' : 'Since', optional: true),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              label: _since == null ? (es ? 'Elegir fecha' : 'Pick a date') : DateFormat.yMMM(context.dateLocale).format(_since!),
              icon: PhosphorIcons.calendarBlank(),
              density: PrismControlDensity.compact,
              onPressed: () async {
                final d = await showPrismDatePicker(context: context, initialDate: _since ?? DateTime.now(), firstDate: DateTime(1900), lastDate: DateTime.now());
                if (d != null) setState(() => _since = d);
              },
            ),
          ),
          HealthFormLabel(es ? 'Notas' : 'Notes', optional: true),
          PrismTextField(controller: _notes, minLines: 1, maxLines: 4),
          PrismSwitchRow(title: es ? 'Activa' : 'Active', value: _active, onChanged: (v) => setState(() => _active = v), padding: const EdgeInsets.symmetric(vertical: 8)),
          const SizedBox(height: 8),
          Row(
            children: [
              if (widget.existing != null) ...[
                PrismButton(
                  label: es ? 'Eliminar' : 'Delete',
                  tone: PrismButtonTone.destructive,
                  onPressed: () async {
                    await ref.read(healthHubActionsProvider).deleteRecord(widget.existing!.record);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: PrismButton(
                  label: es ? 'Guardar' : 'Save',
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  onPressed: () async {
                    if (_name.text.trim().isEmpty) return;
                    await ref.read(healthHubActionsProvider).saveCondition(
                      editing: widget.existing?.record,
                      name: _name.text,
                      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                      fields: {'source': _source, 'by': _source == ConditionSource.diagnosed && _by.text.trim().isNotEmpty ? _by.text.trim() : null, 'since': _since?.toIso8601String(), 'active': _active},
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
