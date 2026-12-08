import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/domain/models/work.dart';
import 'package:prism_plurality/features/health/health_export.dart' show pdfSafe;
import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/utils/money.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// One shift as exported. Headmate names are only filled when asked for.
class WorkExportRow {
  const WorkExportRow({
    required this.session,
    required this.jobName,
    required this.paidSeconds,
    required this.unpaidBreakSeconds,
    required this.earningsCents,
    required this.tipsCents,
    required this.bonusCents,
    this.position,
    this.headmates = const [],
  });
  final WorkSession session;
  final String jobName;
  final int paidSeconds;
  final int unpaidBreakSeconds;
  final int earningsCents;
  final int tipsCents;
  final int bonusCents;
  final String? position;
  final List<String> headmates;
}

List<WorkExportRow> workExportRows({
  required List<WorkSession> sessions,
  required Map<String, JobProfile> jobs,
  required Map<String, ShiftMeta> metas,
  required DateTime from,
  required DateTime to,
  required DateTime now,
  String? jobId,
  String Function(String memberId)? memberName,
}) {
  final out = <WorkExportRow>[];
  for (final s in dedupeSessions(sessions)) {
    if (jobId != null && s.jobId != jobId) continue;
    final d = dayOf(s.startedAt);
    if (d.isBefore(from) || !d.isBefore(to)) continue;
    final m = metas[s.id];
    final paid = s.workedAt(now).inSeconds;
    out.add(
      WorkExportRow(
        session: s,
        jobName: jobs[s.jobId]?.name ?? '',
        paidSeconds: paid,
        unpaidBreakSeconds: s.breakSeconds,
        earningsCents: estimateEarningsCents(paid, s.hourlyRateCents),
        tipsCents: m?.tipsCents ?? 0,
        bonusCents: (m?.bonusCents ?? 0) + (m?.extraCents ?? 0),
        position: m?.position,
        headmates: memberName == null
            ? const []
            : [
                for (final id in m?.members ?? [if (s.memberId != null) s.memberId!]) memberName(id),
              ],
      ),
    );
  }
  out.sort((a, b) => a.session.startedAt.compareTo(b.session.startedAt));
  return out;
}

String _csvCell(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String workRowsCsv(List<WorkExportRow> rows, {bool includeHeadmates = false}) {
  final b = StringBuffer();
  final head = [
    'Date',
    'Job',
    'Position',
    'Start',
    'End',
    'Unpaid break (min)',
    'Paid hours',
    'Rate',
    'Estimated pay',
    'Tips',
    'Bonus/other',
    'Currency',
    'Note',
    if (includeHeadmates) 'Headmates',
  ];
  b.writeln(head.map(_csvCell).join(','));
  for (final r in rows) {
    final s = r.session;
    b.writeln(
      [
        dayKey(s.startedAt),
        r.jobName,
        r.position,
        DateFormat('HH:mm').format(s.startedAt),
        s.endedAt == null ? '' : DateFormat('HH:mm').format(s.endedAt!),
        r.unpaidBreakSeconds ~/ 60,
        (r.paidSeconds / 3600).toStringAsFixed(2),
        (s.hourlyRateCents / 100).toStringAsFixed(2),
        (r.earningsCents / 100).toStringAsFixed(2),
        (r.tipsCents / 100).toStringAsFixed(2),
        (r.bonusCents / 100).toStringAsFixed(2),
        s.currencyCode,
        s.note,
        if (includeHeadmates) r.headmates.join('; '),
      ].map(_csvCell).join(','),
    );
  }
  return b.toString();
}

/// Warnings a timesheet should show before it is shared.
List<String> timesheetWarnings(BuildContext context, List<WorkExportRow> rows, DateTime now) {
  final w = <String>[];
  final open = rows.where((r) => r.session.endedAt == null).length;
  if (open > 0) w.add(tr(context, '$open shift(s) are still running.', '$open turno(s) siguen en curso.'));
  final sorted = [...rows]..sort((a, b) => a.session.startedAt.compareTo(b.session.startedAt));
  for (var i = 1; i < sorted.length; i++) {
    final prev = sorted[i - 1].session;
    if ((prev.endedAt ?? now).isAfter(sorted[i].session.startedAt)) {
      w.add(
        tr(
          context,
          'Two shifts overlap on ${DateFormat.MMMd().format(prev.startedAt)}.',
          'Dos turnos se solapan el ${DateFormat.MMMd().format(prev.startedAt)}.',
        ),
      );
    }
  }
  for (final r in rows) {
    if (r.paidSeconds > 14 * 3600) {
      w.add(
        tr(
          context,
          'A shift on ${DateFormat.MMMd().format(r.session.startedAt)} is over 14 hours.',
          'Un turno del ${DateFormat.MMMd().format(r.session.startedAt)} supera 14 horas.',
        ),
      );
    }
    if (r.session.hourlyRateCents == 0) {
      w.add(
        tr(
          context,
          'A shift on ${DateFormat.MMMd().format(r.session.startedAt)} has no wage.',
          'Un turno del ${DateFormat.MMMd().format(r.session.startedAt)} no tiene salario.',
        ),
      );
    }
  }
  return w;
}

Future<List<int>> timesheetPdf({
  required String title,
  required String subtitle,
  required List<WorkExportRow> rows,
  bool includeHeadmates = false,
}) async {
  final doc = pw.Document();
  final total = rows.fold<int>(0, (n, r) => n + r.paidSeconds);
  final cents = rows.fold<int>(0, (n, r) => n + r.earningsCents + r.tipsCents + r.bonusCents);
  final cur = rows.firstOrNull?.session.currencyCode ?? 'USD';
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      build: (_) => [
        pw.Text(pdfSafe(title), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.Text(pdfSafe(subtitle), style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          headers: [
            'Date',
            'Job',
            'Start',
            'End',
            'Break',
            'Hours',
            'Rate',
            'Est. pay',
            if (includeHeadmates) 'Headmates',
          ],
          data: [
            for (final r in rows)
              [
                DateFormat('EEE MMM d').format(r.session.startedAt),
                pdfSafe(r.jobName),
                DateFormat('HH:mm').format(r.session.startedAt),
                r.session.endedAt == null ? '-' : DateFormat('HH:mm').format(r.session.endedAt!),
                '${r.unpaidBreakSeconds ~/ 60}m',
                fmtDuration(r.paidSeconds),
                pdfSafe(formatMoneyCents(r.session.hourlyRateCents, r.session.currencyCode)),
                pdfSafe(
                  formatMoneyCents(r.earningsCents + r.tipsCents + r.bonusCents, r.session.currencyCode),
                ),
                if (includeHeadmates) pdfSafe(r.headmates.join(', ')),
              ],
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          pdfSafe('Total: ${fmtDuration(total)} · ${formatMoneyCents(cents, cur)} (estimated gross)'),
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Shares text as a file, falling back to the clipboard.
Future<void> shareWorkFile(BuildContext context, String name, {String? text, List<int>? bytes}) async {
  try {
    if (kIsWeb && text != null) {
      await SharePlus.instance.share(ShareParams(text: text, subject: name));
      return;
    }
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    if (bytes != null) {
      await f.writeAsBytes(bytes);
    } else {
      await f.writeAsString(text ?? '');
    }
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: name));
  } catch (_) {
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
    }
  }
}

// ── Calendar files ───────────────────────────────────────────────────────────

String _icsTime(DateTime t) => '${DateFormat("yyyyMMdd'T'HHmmss").format(t.toUtc())}Z';
String _icsText(String s) =>
    s.replaceAll('\\', '\\\\').replaceAll(';', '\\;').replaceAll(',', '\\,').replaceAll('\n', '\\n');

String plannedToIcs(List<PlannedShift> shifts, Map<String, JobProfile> jobs) {
  final b = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Prism//Work//EN');
  for (final s in shifts) {
    b
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:${s.id}@prism-work')
      ..writeln('DTSTAMP:${_icsTime(DateTime.now())}')
      ..writeln('DTSTART:${_icsTime(s.start)}')
      ..writeln('DTEND:${_icsTime(s.end)}')
      ..writeln(
        'SUMMARY:${_icsText('${jobs[s.jobId]?.name ?? 'Work'}${s.label != null ? ' · ${s.label}' : ''}')}',
      )
      ..writeln('END:VEVENT');
  }
  b.writeln('END:VCALENDAR');
  return b.toString();
}

/// Events found in an .ics file: (start, end, summary).
List<(DateTime, DateTime, String)> parseIcs(String text) {
  final lines = <String>[];
  for (final raw in const LineSplitter().convert(text)) {
    if ((raw.startsWith(' ') || raw.startsWith('\t')) && lines.isNotEmpty) {
      lines[lines.length - 1] += raw.substring(1);
    } else {
      lines.add(raw);
    }
  }
  DateTime? parse(String v) {
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$').firstMatch(v.trim());
    if (m == null) return null;
    final parts = [for (var i = 1; i <= 6; i++) int.tryParse(m.group(i) ?? '0') ?? 0];
    return m.group(7) == 'Z'
        ? DateTime.utc(parts[0], parts[1], parts[2], parts[3], parts[4], parts[5]).toLocal()
        : DateTime(parts[0], parts[1], parts[2], parts[3], parts[4], parts[5]);
  }

  final out = <(DateTime, DateTime, String)>[];
  DateTime? s;
  DateTime? e;
  var summary = '';
  for (final l in lines) {
    if (l == 'BEGIN:VEVENT') {
      s = null;
      e = null;
      summary = '';
    } else if (l.startsWith('DTSTART')) {
      s = parse(l.substring(l.indexOf(':') + 1));
    } else if (l.startsWith('DTEND')) {
      e = parse(l.substring(l.indexOf(':') + 1));
    } else if (l.startsWith('SUMMARY')) {
      summary = l
          .substring(l.indexOf(':') + 1)
          .replaceAll('\\,', ',')
          .replaceAll('\\;', ';')
          .replaceAll('\\n', ' ');
    } else if (l == 'END:VEVENT' && s != null) {
      out.add((s, e ?? s.add(const Duration(hours: 1)), summary));
    }
  }
  return out;
}

Future<String?> pickIcsText() async {
  final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['ics'], withData: true);
  final f = res?.files.singleOrNull;
  if (f == null) return null;
  if (f.bytes != null) return utf8.decode(f.bytes!, allowMalformed: true);
  if (f.path != null) return File(f.path!).readAsString();
  return null;
}
