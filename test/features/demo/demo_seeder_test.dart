import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/database/app_database.dart';
import 'package:prism_plurality/core/database/database_provider.dart';
import 'package:prism_plurality/features/demo/demo_seeder.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

void main() {
  testWidgets('demo fills the newer pages too', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.runAsync(() => DemoSeeder(ref, days: 30).run());

    final kinds = await tester.runAsync(
      () => db.select(db.trackerRecords).get(),
    );
    final have = {for (final r in kinds!) r.kind};
    for (final k in [
      TrackerKind.noteMeta,
      TrackerKind.noteFolder,
      TrackerKind.financeTxn,
      TrackerKind.financeAccount,
      TrackerKind.financeBudget,
      TrackerKind.financeRecurring,
      TrackerKind.schoolClass,
      TrackerKind.schoolAssignment,
      TrackerKind.relationship,
      TrackerKind.healthCheckin,
      TrackerKind.cozyPost,
      TrackerKind.cozyPlant,
    ]) {
      expect(have, contains(k), reason: k);
    }
    final notes = await tester.runAsync(() => db.select(db.notes).get());
    expect(notes!.length, greaterThanOrEqualTo(8));
  });
}
