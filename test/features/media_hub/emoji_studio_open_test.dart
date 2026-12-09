import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_studio_screen.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_widgets.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';

TrackerRecord _r(String id, String kind, Map<String, Object?> f) => TrackerRecord(
  id: id,
  kind: kind,
  data: jsonEncode(f),
  createdAt: DateTime(2026),
  modifiedAt: DateTime(2026),
);

void main() {
  testWidgets('emoji studio opens', (t) async {
    final records = {
      EmojiKind.emoji: [
        _r('e1', EmojiKind.emoji, {'code': 'wave', 'img': 'x'}),
        _r('e2', EmojiKind.emoji, {'code': 'cat', 'img': 'y', 'sticker': true}),
      ],
    };
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          trackerKindProvider.overrideWith(
            (ref, k) => AsyncValue.data(records[k] ?? const <TrackerRecord>[]),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EmojiStudioScreen(),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    for (final tab in ['Stickers', 'Packs', 'Settings']) {
      await t.tap(find.text(tab).first);
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('a large pack only builds the tiles on screen', (t) async {
    final records = {
      EmojiKind.emoji: [for (var i = 0; i < 400; i++) _r('e$i', EmojiKind.emoji, {'code': 'e$i', 'img': 'x$i'})],
    };
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          trackerKindProvider.overrideWith((ref, k) => AsyncValue.data(records[k] ?? const <TrackerRecord>[])),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EmojiStudioScreen(),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    final built = find.byType(CustomEmojiImage).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(150));
    expect(t.takeException(), isNull);
  });
}
