import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

void main() {
  Widget page({bool active = true, bool reduced = false}) => TestApp(
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: PageActivityScope(
        isActive: active,
        child: const NullStatus(illustration: Illustration.history),
      ),
    ),
  );

  testWidgets('a kept tab replays only when shown again or tapped', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await tester.pumpWidget(page());
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tap(find.byType(EmptyIllustration));
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(active: false));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(page());
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion suppresses both replay triggers', (tester) async {
    await tester.pumpWidget(page(active: false, reduced: true));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(reduced: true));
    await tester.tap(find.byType(EmptyIllustration));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
