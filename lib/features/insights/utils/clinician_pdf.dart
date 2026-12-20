import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// A table in the report.
class ReportTable {
  const ReportTable(this.headers, this.rows, {this.caption, this.flex});
  final String? caption;
  final List<String> headers;
  final List<List<String>> rows;

  /// Relative column widths.
  final List<double>? flex;
}

/// One section of the report.
class ReportSection {
  const ReportSection({
    required this.title,
    this.facts = const [],
    this.tables = const [],
    this.notes = const [],
    this.logged,
  });
  final String title;

  /// (label, value) pairs shown as a summary grid.
  final List<(String, String)> facts;
  final List<ReportTable> tables;
  final List<String> notes;

  /// Which days in the period have records, for the activity strip.
  final Set<DateTime>? logged;
}

/// Everything the PDF needs, already worded and filtered.
class ReportDoc {
  const ReportDoc({
    required this.title,
    required this.subtitle,
    required this.from,
    required this.to,
    required this.sections,
    required this.disclaimer,
    required this.loggedLabel,
    required this.notLoggedLabel,
  });
  final String title;
  final List<String> subtitle;
  final DateTime from;
  final DateTime to;
  final List<ReportSection> sections;
  final String disclaimer;
  final String loggedLabel;
  final String notLoggedLabel;
}

/// The PDF's built-in font covers Latin-1; swap the rest.
String pdfText(String s) {
  const swap = {
    '•': '-', '→': '->', '’': "'", '‘': "'", '“': '"', '”': '"', '—': '-', '–': '-', '…': '...', '·': '-', '⇄': '<>',
  };
  final b = StringBuffer();
  for (final ch in s.runes) {
    final c = String.fromCharCode(ch);
    b.write(swap[c] ?? (ch <= 0xFF ? c : '?'));
  }
  return b.toString();
}

const _accent = PdfColor.fromInt(0xFF5B4BB7);
const _muted = PdfColor.fromInt(0xFF6B6B78);
const _line = PdfColor.fromInt(0xFFDDDCE6);
const _soft = PdfColor.fromInt(0xFFF3F1FA);

Future<Uint8List> buildClinicianPdf(ReportDoc d) async {
  final doc = pw.Document(title: pdfText(d.title));
  pw.Widget strip(Set<DateTime> logged) {
    final days = <DateTime>[];
    for (var x = DateTime(d.from.year, d.from.month, d.from.day); !x.isAfter(d.to); x = DateTime(x.year, x.month, x.day + 1)) {
      days.add(x);
    }
    final lead = (days.first.weekday + 6) % 7;
    final cells = [for (var i = 0; i < lead; i++) null, ...days];
    final weeks = (cells.length / 7).ceil();
    final size = days.length > 200 ? 5.0 : 7.0;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (var w = 0; w < weeks; w++)
              pw.Padding(
                padding: const pw.EdgeInsets.only(right: 1.5),
                child: pw.Column(
                  children: [
                    for (var r = 0; r < 7; r++)
                      () {
                        final i = w * 7 + r;
                        final day = i < cells.length ? cells[i] : null;
                        return pw.Container(
                          width: size,
                          height: size,
                          margin: const pw.EdgeInsets.only(bottom: 1.5),
                          decoration: pw.BoxDecoration(
                            color: day == null ? PdfColors.white : (logged.contains(day) ? _accent : _line),
                            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(1)),
                          ),
                        );
                      }(),
                  ],
                ),
              ),
          ],
        ),
        pw.SizedBox(height: 3),
        pw.Row(
          children: [
            pw.Container(width: 6, height: 6, color: _accent),
            pw.SizedBox(width: 3),
            pw.Text(pdfText(d.loggedLabel), style: const pw.TextStyle(fontSize: 7, color: _muted)),
            pw.SizedBox(width: 10),
            pw.Container(width: 6, height: 6, color: _line),
            pw.SizedBox(width: 3),
            pw.Text(pdfText(d.notLoggedLabel), style: const pw.TextStyle(fontSize: 7, color: _muted)),
          ],
        ),
      ],
    );
  }

  pw.Widget facts(List<(String, String)> f) => pw.Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (label, value) in f)
        pw.Container(
          width: 120,
          padding: const pw.EdgeInsets.all(7),
          decoration: const pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.all(pw.Radius.circular(4))),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(pdfText(value), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Text(pdfText(label), style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
            ],
          ),
        ),
    ],
  );

  // Returned as separate widgets so long tables can run across pages.
  List<pw.Widget> table(ReportTable t) => [
      if (t.caption != null) ...[
        pw.Text(pdfText(t.caption!), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
      ],
      pw.TableHelper.fromTextArray(
        headers: [for (final h in t.headers) pdfText(h)],
        data: [
          for (final r in t.rows) [for (final c in r) pdfText(c)],
        ],
        columnWidths: t.flex == null
            ? null
            : {for (final (i, f) in t.flex!.indexed) i: pw.FlexColumnWidth(f)},
        headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: _accent),
        cellStyle: const pw.TextStyle(fontSize: 8),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        oddRowDecoration: const pw.BoxDecoration(color: _soft),
        border: null,
        cellAlignment: pw.Alignment.centerLeft,
        headerAlignment: pw.Alignment.centerLeft,
      ),
    ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
      footer: (c) => pw.Row(
        children: [
          pw.Expanded(child: pw.Text(pdfText(d.title), style: const pw.TextStyle(fontSize: 7, color: _muted))),
          pw.Text('${c.pageNumber} / ${c.pagesCount}', style: const pw.TextStyle(fontSize: 7, color: _muted)),
        ],
      ),
      build: (_) => [
        pw.Text(pdfText(d.title), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _accent)),
        pw.SizedBox(height: 4),
        for (final s in d.subtitle) pw.Text(pdfText(s), style: const pw.TextStyle(fontSize: 9, color: _muted)),
        pw.SizedBox(height: 8),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _line), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4))),
          child: pw.Text(pdfText(d.disclaimer), style: const pw.TextStyle(fontSize: 8, color: _muted)),
        ),
        for (final s in d.sections) ...[
          pw.SizedBox(height: 16),
          pw.Header(
            level: 1,
            decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _accent, width: 1.2))),
            child: pw.Text(pdfText(s.title), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ),
          if (s.facts.isNotEmpty) ...[facts(s.facts), pw.SizedBox(height: 8)],
          if (s.logged != null) ...[strip(s.logged!), pw.SizedBox(height: 8)],
          for (final t in s.tables) ...[...table(t), pw.SizedBox(height: 8)],
          for (final n in s.notes)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(pdfText('- $n'), style: const pw.TextStyle(fontSize: 9)),
            ),
        ],
      ],
    ),
  );
  return doc.save();
}
