import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/nfc/nfc_stickers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/wardrobe/wardrobe_data.dart';
import 'package:prism_plurality/features/wardrobe/wardrobe_screen.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

import '../../helpers/fake_repositories.dart';

// Fictional data only.
final _t = DateTime(2026, 12, 20);
TrackerRecord _rec(String id, String kind, String title, Map<String, Object?> fields) =>
    TrackerRecord(id: id, kind: kind, title: title, createdAt: _t, modifiedAt: _t).withFields(fields);

WardrobePiece _p(String id, String cat, {List<String> members = const [], bool comfort = false, int? worn}) =>
    WardrobePiece(_rec(id, WardrobeKind.piece, id, {'category': cat, 'members': members, 'comfort': comfort, 'worn': worn}));

WardrobeOutfit _o(String id, {List<String> members = const [], bool comfort = false, int? worn, List<String> occasions = const []}) =>
    WardrobeOutfit(_rec(id, WardrobeKind.outfit, id, {'pieces': ['a'], 'members': members, 'comfort': comfort, 'worn': worn, 'occasions': occasions}));

final _ivy = Member(id: 'm1', name: 'Ivy', emoji: '🌿', createdAt: DateTime(2026));

void main() {
  group('Wardrobe suggestions', () {
    test('saved outfits: theirs first, then least recently worn; comfort first on hard days', () {
      final outfits = [
        _o('shared-new', worn: 50),
        _o('ivy-worn', members: ['m1'], worn: 100),
        _o('ivy-never', members: ['m1']),
        _o('oak-only', members: ['m2']),
        _o('ivy-comfort', members: ['m1'], comfort: true, worn: 200),
        _o('pajamas', occasions: ['sleep']),
      ];
      expect(suggestOutfits(outfits, 'm1').map((o) => o.id), ['ivy-never', 'ivy-worn', 'ivy-comfort', 'shared-new']);
      expect(suggestOutfits(outfits, 'm1', hardDay: true).first.id, 'ivy-comfort');
      expect(suggestOutfits(outfits, 'm1', occasion: 'sleep').map((o) => o.id), ['pajamas']);
      expect(suggestOutfits(outfits, null).length, 5);
    });

    test('putting an outfit together from pieces', () {
      final pieces = [
        _p('tee', 'top', members: ['m1']),
        _p('jeans', 'bottom'),
        _p('boots', 'shoes'),
        _p('oak-shirt', 'top', members: ['m2']),
        _p('pjs', 'sleep'),
      ];
      for (var seed = 0; seed < 20; seed++) {
        final ids = composeOutfit(pieces, 'm1', random: math.Random(seed));
        expect(ids.take(3), ['tee', 'jeans', 'boots']);
      }
      // A dress is enough on its own.
      expect(composeOutfit([_p('dress', 'dress')], null), ['dress']);
      // Only a top isn't.
      expect(composeOutfit([_p('tee', 'top')], null), isEmpty);
      // Hard day picks the comfort piece.
      final comfy = [_p('stiff', 'top'), _p('soft', 'top', comfort: true), _p('jeans', 'bottom')];
      for (var seed = 0; seed < 10; seed++) {
        expect(composeOutfit(comfy, null, hardDay: true, random: math.Random(seed)).first, 'soft');
      }
    });

    testWidgets('the page offers ideas for whoever is fronting', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(480, 1400);
      addTearDown(t.view.reset);
      final recs = [
        _rec('a', WardrobeKind.piece, 'Green hoodie', {'category': 'outer', 'comfort': true}),
        _rec('b', WardrobeKind.piece, 'Star tee', {'category': 'top'}),
        _rec('o', WardrobeKind.outfit, 'Cozy Sunday', {'pieces': ['a', 'b'], 'comfort': true}),
      ];
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            memberRepositoryProvider.overrideWithValue(FakeMemberRepository()..seed([_ivy])),
            trackerRecordsProvider.overrideWith((ref) => Stream.value(recs)),
            currentFronterProvider.overrideWith((ref) => Stream.value(_ivy)),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: const [Locale('en')],
            builder: (context, c) => PrismToastHost(child: c!),
            home: const Scaffold(body: WardrobeView()),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Ideas for Ivy, from what they like.'), findsOneWidget);
      expect(find.text('Cozy Sunday'), findsOneWidget);
      await t.tap(find.text('Pieces (2)'));
      await t.pumpAndSettle();
      expect(find.text('Green hoodie'), findsOneWidget);
      expect(find.text('Star tee'), findsOneWidget);
      await t.tap(find.text('Suggest'));
      await t.pumpAndSettle();
      expect(find.text('For Ivy, how about…'), findsOneWidget);
      expect(find.text('Cozy Sunday 💛'), findsOneWidget);
    });
  });

  group('NFC stickers', () {
    test('a sticker holds only a code', () {
      expect(nfcStickerUri('1234-abcd'), 'prismtag://t/1234-abcd');
      final s = NfcSticker(_rec('x', nfcStickerKind, 'Key hook', {'action': 'lost', 'target': 'i1', 'place': 'Hook by the door', 'taps': 3}));
      expect(s.action, 'lost');
      expect(s.place, 'Hook by the door');
      expect(s.taps, 3);
      expect(s.written, isFalse);
      expect(NfcSticker(_rec('y', nfcStickerKind, '', {})).action, 'front');
    });

    test('every action has a label and pages point at real routes', () {
      expect(nfcActions.map((a) => a.$1).toSet(), {'front', 'sleep', 'location', 'lost', 'mood', 'journal', 'page'});
      for (final (r, _, _) in nfcPages()) {
        expect(r, startsWith('/'));
      }
    });
  });
}
