import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/insights/utils/clinician_pdf.dart';

void main() {
  test('pdfText swaps characters the built-in font lacks', () {
    expect(pdfText('a → b — “c” ✨'), 'a -> b - "c" ?');
  });

  test('builds a multi-section report', () async {
    final from = DateTime(2026, 3, 1), to = DateTime(2026, 3, 30);
    final bytes = await buildClinicianPdf(
      ReportDoc(
        title: 'Prism summary for a clinician',
        subtitle: const ['Period: Mar 1 - Mar 30, 2026'],
        from: from,
        to: to,
        disclaimer: 'Self-reported observations, not diagnoses.',
        loggedLabel: 'Logged',
        notLoggedLabel: 'Nothing logged',
        sections: [
          ReportSection(
            title: 'Sleep',
            logged: {for (var i = 1; i <= 30; i += 2) DateTime(2026, 3, i)},
            facts: const [('Nights logged', '15 / 30'), ('Average per night', '6.8 h')],
            tables: [
              ReportTable(
                const ['Night', 'Length'],
                [for (var i = 1; i <= 60; i++) ['Mar $i', '7h 0${i % 10}m']],
                flex: const [2, 1],
              ),
            ],
          ),
          const ReportSection(title: 'Dissociation', notes: ['Left out: dissociation is locked.']),
        ],
      ),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final out = Platform.environment['CLINICIAN_PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
