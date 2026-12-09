// Export and import for the journal: plain text, Markdown, JSON, HTML, PDF
// and Prism's own format. Nothing is uploaded; files go to the share sheet.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:share_plus/share_plus.dart';

const jxExportFormats = <(String, String, String)>[
  ('txt', 'Plain text (.txt)', 'Texto (.txt)'),
  ('md', 'Markdown (.md)', 'Markdown (.md)'),
  ('json', 'JSON (.json)', 'JSON (.json)'),
  ('html', 'Web page (.html)', 'Página web (.html)'),
  ('pdf', 'PDF (.pdf)', 'PDF (.pdf)'),
  ('native', 'Prism backup (.prismjournal)', 'Copia de Prism (.prismjournal)'),
];

Future<String?> jxPickFormat(BuildContext context) => PrismSheet.show<String>(
  context: context,
  title: tr(context, 'Export as', 'Exportar como'),
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (id, en, es) in jxExportFormats)
        PrismListRow(title: Text(tr(ctx, en, es)), onTap: () => Navigator.of(ctx).pop(id)),
    ],
  ),
);

/// Asks for a format, writes the file and opens the share sheet.
Future<void> jxShareEntries(
  BuildContext context,
  WidgetRef ref,
  List<JxEntry> entries, {
  List<JxDream> dreams = const [],
  bool includeLibrary = false,
  String? format,
}) async {
  final f = format ?? await jxPickFormat(context);
  if (f == null || !context.mounted) return;
  final es = jxEs(context);
  final names = {for (final m in ref.read(jxMembersProvider).values) m.id: memberLabel(m)};
  final extra = <TrackerRecord>[];
  if (f == 'native' && includeLibrary) {
    for (final k in [...JxKind.permanent, JxKind.category, JxKind.reflection]) {
      if (k == JxKind.settings) continue;
      extra.addAll(ref.read(trackerKindProvider(k)).value ?? const []);
    }
  }
  try {
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final base = p.join(dir.path, 'prism-journal-$stamp');
    final File file;
    if (f == 'pdf') {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            for (final e in entries) ...[
              pw.Header(level: 1, text: e.displayTitle(es)),
              pw.Paragraph(
                text: [
                  jxDateLabelPlain(e.at),
                  if (e.authors.isNotEmpty) e.authors.map((a) => names[a] ?? '?').join(', '),
                ].join(' · '),
                style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
              ),
              for (final para in jxPlain(e.body).split('\n'))
                if (para.trim().isNotEmpty) pw.Paragraph(text: para),
              pw.Divider(),
            ],
            for (final d in dreams) ...[
              pw.Header(level: 1, text: d.displayTitle(es)),
              pw.Paragraph(
                text: jxDateLabelPlain(d.at),
                style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
              ),
              for (final para in d.plain.split('\n'))
                if (para.trim().isNotEmpty) pw.Paragraph(text: para),
              pw.Divider(),
            ],
          ],
        ),
      );
      file = File('$base.pdf');
      await file.writeAsBytes(await doc.save());
    } else {
      final ext = f == 'native' ? 'prismjournal' : f;
      file = File('$base.$ext');
      await file.writeAsString(jxExport(entries, f, dreams: dreams, extra: extra, names: names, es: es));
    }
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  } catch (_) {
    if (context.mounted) {
      PrismToast.show(
        context,
        message: tr(
          context,
          'Couldn’t export. Try another format.',
          'No se pudo exportar. Prueba otro formato.',
        ),
      );
    }
  }
}

String jxDateLabelPlain(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Imports a Prism journal backup, or a .txt/.md file as one entry each.
Future<void> jxImport(BuildContext context, WidgetRef ref) async {
  final res = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['prismjournal', 'json', 'txt', 'md'],
    allowMultiple: true,
  );
  if (res == null || !context.mounted) return;
  final a = ref.read(jxActionsProvider);
  var added = 0;
  var failed = 0;
  for (final f in res.files) {
    final path = f.path;
    if (path == null) continue;
    try {
      final text = await File(path).readAsString();
      final ext = p.extension(path).toLowerCase();
      if (ext == '.prismjournal' || ext == '.json') {
        added += await a.importNative(text);
      } else {
        await a.importText(text, fallbackTitle: p.basenameWithoutExtension(path));
        added++;
      }
    } catch (_) {
      failed++;
    }
  }
  if (!context.mounted) return;
  PrismToast.show(
    context,
    message: failed == 0
        ? tr(context, 'Imported $added item(s)', 'Importados $added elemento(s)')
        : tr(
            context,
            'Imported $added, $failed file(s) couldn’t be read',
            'Importados $added; no se pudieron leer $failed archivo(s)',
          ),
  );
}
