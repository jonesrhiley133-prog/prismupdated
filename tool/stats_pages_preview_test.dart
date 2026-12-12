// Renders the fronting period, session and Insights pages with demo data.
// Run: flutter test --no-pub tool/stats_pages_preview_test.dart
// Output: build/page_previews/<name>.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/core/database/database_provider.dart';
import 'package:prism_plurality/features/demo/demo_seeder.dart';
import 'package:prism_plurality/features/fronting/views/period_detail_screen.dart';
import 'package:prism_plurality/features/fronting/views/session_detail_screen.dart';
import 'package:prism_plurality/features/insights/views/daily_insights_screen.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/theme/app_theme.dart';

import '../test/helpers/prism_golden.dart';

const _size = Size(412, 1900);

void main() {
  testWidgets('stats page previews', (tester) async {
    await loadPrismGoldenFonts();
    tester.view.physicalSize = _size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final key = GlobalKey();
    late WidgetRef ref;
    final page = ValueNotifier<Widget>(const SizedBox());
    final theme = AppTheme.withAppFontFamily(AppTheme.dark(), 'Lexend', preserveDisplayFont: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme,
              darkTheme: theme,
              themeMode: ThemeMode.dark,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RepaintBoundary(
                key: key,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(fontFamilyFallback: ['NotoColorEmoji']),
                  child: ValueListenableBuilder<Widget>(valueListenable: page, builder: (_, w, _) => w),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.runAsync(() => DemoSeeder(ref, days: 45).run());
    final all = await tester.runAsync(() => db.select(db.frontingSessions).get());
    final fronters = [
      for (final s in all!)
        if (s.memberId != null && s.endTime == null && !s.isDeleted) s,
    ];
    // The most recent stretch with two or more different headmates out.
    final done = [...all.where((s) => s.memberId != null && !s.isDeleted)]
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    var group = fronters;
    if ({for (final s in group) s.memberId}.length < 2) {
      for (final first in done) {
        final e = first.endTime ?? DateTime.now();
        final o = [
          for (final s in done)
            if (s.startTime.isBefore(e) && (s.endTime ?? DateTime.now()).isAfter(first.startTime)) s,
        ];
        if ({for (final s in o) s.memberId}.length >= 2) {
          group = o;
          break;
        }
      }
    }
    final out = Directory('build/page_previews')..createSync(recursive: true);
    Future<void> shoot(String name, Widget w, {double height = 1900}) async {
      tester.view.physicalSize = Size(_size.width, height) * 2;
      page.value = w;
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    await shoot(
      'period',
      PeriodDetailScreen(sessionIds: [for (final s in group) s.id], isSessionGroup: false),
    );
    await shoot('session', SessionDetailScreen(sessionId: group.first.id));
    await shoot('insights', const DailyInsightsScreen(showBackButton: true), height: 4300);
    // Unmount everything so providers and their timers are disposed
    // before the test checks for pending timers.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
