import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/shared/widgets/keyboard_clearance.dart';

void main() {
  test('deficit is only the missing keyboard height', () {
    expect(
      KeyboardClearance.deficitPhysical(
        nativeImeBottom: 1000,
        engineInsetBottom: 874,
      ),
      126,
    );
    expect(
      KeyboardClearance.deficitPhysical(
        nativeImeBottom: 1000,
        engineInsetBottom: 1000,
      ),
      0,
    );
    expect(
      KeyboardClearance.deficitPhysical(
        nativeImeBottom: 1000,
        engineInsetBottom: 0,
      ),
      0,
    );
  });

  testWidgets('adds the missing keyboard height to the inset', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 800);
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.prismplural.prism/keyboard'),
      (call) async => {'ime': 900, 'visible': true},
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.prismplural.prism/keyboard'),
        null,
      ),
    );

    double? seen;
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: KeyboardClearance(
          child: Builder(
            builder: (context) {
              seen = MediaQuery.viewInsetsOf(context).bottom;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen, 400);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    // 100 physical px missing at dpr 2 = 50 logical px.
    expect(seen, 450);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
