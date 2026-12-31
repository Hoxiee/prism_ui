import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

void main() {
  for (final wide in [SheetType.sideSheet, SheetType.formSheet]) {
    testWidgets(
      '$wide retains the edit and result across the compact boundary',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(500, 800);
        addTearDown(tester.view.reset);
        final results = <String?>[];
        Widget editor(BuildContext context) => ListView(
          shrinkWrap: true,
          children: [
            const TextField(),
            TextButton(
              onPressed: () => Navigator.pop(context, 'saved'),
              child: const Text('Save'),
            ),
          ],
        );
        await tester.pumpWidget(
          HostApp(
            builder: (context, child) => ViewScope(
              size: MediaQuery.sizeOf(context),
              isMobile: true,
              child: child!,
            ),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  final result = wide == SheetType.formSheet
                      ? await showFormSheet<String>(
                          context: context,
                          builder: editor,
                        )
                      : await showSheet<String>(
                          context: context,
                          builder: editor,
                        );
                  results.add(result);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), 'unsaved');
        for (final width in [1280.0, 600.0, 601.0, 500.0]) {
          tester.view.physicalSize = Size(width, 800);
          await tester.pumpAndSettle();
          expect(
            SheetProvider.of(tester.element(find.text('Save')))?.type,
            width <= 600 ? SheetType.bottomSheet : wide,
          );
          expect(find.text('unsaved'), findsOneWidget);
          expect(results, isEmpty);
        }
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(results, ['saved']);
      },
    );
  }
}
