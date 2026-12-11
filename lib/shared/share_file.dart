import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/shared/ui_kit.dart';

/// Shares [text] as a file named [name] through the system share sheet,
/// falling back to copying it to the clipboard. Nothing is uploaded by
/// Prism; the person chooses where it goes.
Future<void> shareTextFile(BuildContext context, String name, String text) async {
  try {
    if (kIsWeb) {
      await SharePlus.instance.share(ShareParams(text: text, subject: name));
      return;
    }
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, name));
    await f.writeAsString(text);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: name));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
    }
  }
}
