import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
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

  testWidgets('the artwork changes on tap and re-entry, not on rebuild', (
    tester,
  ) async {
    final boundary = GlobalKey();
    Widget scene({bool active = true}) => RepaintBoundary(
      key: boundary,
      child: page(active: active),
    );
    Future<List<int>> pixels() async {
      await tester.pumpAndSettle();
      final layer =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = layer.toImageSync(pixelRatio: .5);
      final bytes = await tester.runAsync(() => image.toByteData());
      image.dispose();
      return bytes!.buffer.asUint8List();
    }

    await tester.pumpWidget(scene());
    final initial = await pixels();
    await tester.pumpWidget(scene());
    expect(listEquals(await pixels(), initial), isTrue);
    await tester.tap(find.byType(EmptyIllustration));
    final changed = await pixels();
    expect(listEquals(changed, initial), isFalse);
    await tester.pumpWidget(scene(active: false));
    await tester.pumpWidget(scene());
    final returned = await pixels();
    expect(listEquals(returned, changed), isFalse);
    expect(listEquals(returned, initial), isFalse);
  });

  testWidgets('hiding a busy tab cancels queued motion', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EmptyIllustration));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byType(EmptyIllustration));
    await tester.pumpWidget(page(active: false));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(page(reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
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
