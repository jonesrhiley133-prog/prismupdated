/// Exporting and sharing notes: files through the system share sheet and
/// posting into a Prism Chat conversation.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/studio/notes_io.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/notes/studio/studio_sheets.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Export formats offered for notes.
abstract final class NoteExport {
  static const md = 'md';
  static const txt = 'txt';
  static const html = 'html';
  static const pdf = 'pdf';
  static const backup = 'prismnotes';
}

String safeFileName(String title, String fallback) {
  final s = title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
  return s.isEmpty ? fallback : (s.length > 60 ? s.substring(0, 60) : s);
}

/// Shares bytes as a file (or downloads on the web).
Future<void> shareBytesFile(BuildContext context, String name, Uint8List bytes, String mime) async {
  try {
    if (kIsWeb) {
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, name: name, mimeType: mime)], fileNameOverrides: [name]));
      return;
    }
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    await f.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: mime)], subject: name));
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: tr(context, 'Couldn’t export: $e', 'No se pudo exportar: $e'));
  }
}

/// Exports one note in [format].
Future<void> exportOneNote(BuildContext context, WidgetRef ref, NoteView v, String format) async {
  final names = ref.read(memberNameMapProvider);
  final author = v.note.memberId == null ? null : names[v.note.memberId];
  final base = safeFileName(v.title, 'note');
  switch (format) {
    case NoteExport.md:
      await shareTextFile(context, '$base.md', exportMarkdown(v, author: author));
    case NoteExport.txt:
      await shareTextFile(context, '$base.txt', exportText(v));
    case NoteExport.html:
      await shareTextFile(context, '$base.html', exportHtml(v, author: author));
    case NoteExport.pdf:
      final bytes = await exportPdf(v, author: author);
      if (context.mounted) await shareBytesFile(context, '$base.pdf', bytes, 'application/pdf');
    case NoteExport.backup:
      await shareTextFile(context, '$base.prismnotes', writeNotesBackup(notes: [v]));
  }
}

/// Exports many notes as one Prism backup file.
Future<void> exportNotesBackup(BuildContext context, WidgetRef ref, List<NoteView> notes, {bool withSetup = true}) async {
  final extras = withSetup
      ? [
          ...ref.read(noteNotebooksProvider).map((b) => b.record),
          ...ref.read(noteFoldersProvider).map((f) => f.record),
          ...ref.read(customNoteTemplatesProvider),
          ...ref.read(trackerKindProvider('note.tag')).value ?? const <TrackerRecord>[],
          ...ref.read(trackerKindProvider('note.smart')).value ?? const <TrackerRecord>[],
        ]
      : const <TrackerRecord>[];
  final now = DateTime.now();
  final name = 'prism-notes-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.prismnotes';
  await shareTextFile(context, name, writeNotesBackup(notes: notes, extras: extras));
}

/// The export menu for one note.
Future<void> showExportMenu(BuildContext context, WidgetRef ref, NoteView v) => showHubActions(
  context,
  title: tr(context, 'Export note', 'Exportar nota'),
  actions: [
    HubAction(PhosphorIcons.fileText(), 'Markdown (.md)', () => exportOneNote(context, ref, v, NoteExport.md)),
    HubAction(PhosphorIcons.textT(), tr(context, 'Plain text (.txt)', 'Texto (.txt)'), () => exportOneNote(context, ref, v, NoteExport.txt)),
    HubAction(PhosphorIcons.fileHtml(), tr(context, 'Web page (.html)', 'Página web (.html)'), () => exportOneNote(context, ref, v, NoteExport.html)),
    HubAction(PhosphorIcons.filePdf(), 'PDF', () => exportOneNote(context, ref, v, NoteExport.pdf)),
    HubAction(PhosphorIcons.archive(), tr(context, 'Prism backup (.prismnotes)', 'Copia de Prism (.prismnotes)'), () => exportOneNote(context, ref, v, NoteExport.backup),
        subtitle: tr(context, 'Keeps notebook, tags, look and authors', 'Conserva cuaderno, etiquetas, aspecto y autores')),
  ],
);

/// Posts a note into a Prism Chat conversation, as the chosen headmate.
Future<void> shareNoteToChat(BuildContext context, WidgetRef ref, NoteView v) async {
  final convs = (ref.read(conversationsProvider).value ?? const []).where((c) => !c.archivedForEveryone).toList();
  if (convs.isEmpty) {
    PrismToast.show(context, message: tr(context, 'There are no chats to share to yet.', 'Aún no hay chats para compartir.'));
    return;
  }
  var author = ref.read(primaryFronterIdProvider);
  if (author == null) {
    author = await pickMember(context, ref, title: tr(context, 'Share as', 'Compartir como'));
    if (author == null || author.isEmpty) return;
  }
  if (!context.mounted) return;
  String? target;
  await PrismSheet.show(
    context: context,
    title: tr(context, 'Share in Chat', 'Compartir en Chat'),
    builder: (ctx) => Flexible(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
        if (v.isPrivate)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(tr(ctx, 'This note is hidden from previews. Sharing posts its full text to the chat.', 'Esta nota está oculta en vistas previas. Compartir publica todo su texto en el chat.'), style: Theme.of(ctx).textTheme.bodySmall),
          ),
        for (final c in convs)
          StudioRow(
            leading: Text(c.emoji ?? '💬', style: const TextStyle(fontSize: 20)),
            title: c.title ?? tr(ctx, 'Chat', 'Chat'),
            onTap: () {
              target = c.id;
              Navigator.of(ctx).pop();
            },
          ),
      ]),
    ),
  );
  if (target == null || !context.mounted) return;
  final body = notePreview(v.note.body, max: 1500);
  final text = '📝 **${v.title.isEmpty ? tr(context, 'Untitled', 'Sin título') : v.title}**${body.isEmpty ? '' : '\n$body'}';
  try {
    await ref.read(chatNotifierProvider.notifier).sendMessage(conversationId: target!, content: text, authorId: author);
    if (context.mounted) PrismToast.success(context, message: tr(context, 'Shared', 'Compartida'));
  } catch (e) {
    if (context.mounted) PrismToast.error(context, message: tr(context, 'Couldn’t share: $e', 'No se pudo compartir: $e'));
  }
}
