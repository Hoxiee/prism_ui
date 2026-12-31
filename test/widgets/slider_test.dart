import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

void main() {
  BorderSide ring(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(Slider),
        matching: find.byType(DecoratedBox),
      ),
    );
    return ((box.decoration as ShapeDecoration).shape as OutlinedBorder).side;
  }

  testWidgets('a slider reached from the keyboard wears a ring, one that is '
      'dragged does not', (tester) async {
    var value = 0.5;
    await tester.pumpWidget(
      TestApp(
        child: Center(
          child: StatefulBuilder(
            builder: (_, setState) => Slider(
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(Slider), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(ring(tester), BorderSide.none);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final colors = tester.element(find.byType(Slider)).colorScheme;
    expect(ring(tester), focusRingSide(colors, standsOff: true));
    final before = value;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(value, greaterThan(before));
  });
}
