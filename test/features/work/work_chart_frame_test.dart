import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/features/work/center/work_widgets.dart';

void main() {
  Future<(double, int, bool)> layout(WidgetTester t, {required double width, required int count}) async {
    double? got;
    int? every;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: WorkChartFrame(
                height: 200,
                count: count,
                minSlot: 7,
                builder: (context, w, e) {
                  got = w;
                  every = e;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    return (got!, every!, find.byType(SingleChildScrollView).evaluate().isNotEmpty);
  }

  testWidgets('a month fits a small phone without scrolling', (t) async {
    final (w, every, scrolls) = await layout(t, width: 256, count: 31);
    expect(scrolls, isFalse);
    expect(w, lessThanOrEqualTo(256));
    expect(every, greaterThan(1), reason: 'fewer labels when space is tight');
  });

  testWidgets('a year of days scrolls inside the box, page stays put', (t) async {
    final (w, _, scrolls) = await layout(t, width: 320, count: 365);
    expect(scrolls, isTrue);
    expect(w, greaterThan(320));
    final box = t.getSize(find.byType(WorkChartFrame));
    expect(box.width, 320);
    expect(box.height, 200);
  });

  testWidgets('empty data still reserves its height', (t) async {
    final (_, every, scrolls) = await layout(t, width: 400, count: 0);
    expect(scrolls, isFalse);
    expect(every, 1);
    expect(t.getSize(find.byType(WorkChartFrame)).height, 200);
  });

  testWidgets('wide screens show every label', (t) async {
    final (w, every, _) = await layout(t, width: 1100, count: 7);
    expect(w, closeTo(1100, 8));
    expect(every, 1);
  });

  testWidgets('axis reserve grows with large values but stays bounded', (t) async {
    late double small, big;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            small = workAxisReserve(context, ['\$0', '\$5']);
            big = workAxisReserve(context, ['\$0', '\$1,250,000,000']);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(big, greaterThan(small));
    expect(big, lessThanOrEqualTo(80));
  });
}
