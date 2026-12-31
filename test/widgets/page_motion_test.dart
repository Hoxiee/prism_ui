import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

const _top = ValueKey('top');

Future<Color> _pixelAt(WidgetTester tester, Offset point) async {
  final size = tester.view.physicalSize;
  final pixel = point * tester.view.devicePixelRatio;
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final bytes = await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    return image.toByteData();
  });
  final offset = (pixel.dy.floor() * size.width.toInt() + pixel.dx.floor()) * 4;
  final [r, g, b, a] = bytes!.buffer.asUint8List(offset, 4);
  return Color.fromARGB(a, r, g, b);
}

void main() {
  testWidgets('a leaving page keeps its corners in its snapshot', (
    tester,
  ) async {
    final navKey = GlobalKey<NavigatorState>();
    const size = Size(412, 892);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    addTearDown(tester.view.reset);
    const below = Color(0xFF00FF00);
    const above = Color(0xFF0000FF);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: size,
          devicePixelRatio: 2,
          displayCornerRadii: BorderRadius.all(Radius.circular(40)),
        ),
        child: HostApp(
          navigatorKey: navKey,
          home: const ColoredBox(color: below, child: SizedBox.expand()),
        ),
      ),
    );
    navKey.currentState!.push(
      CardPageRoute<void>(
        builder: (_) => const ColoredBox(
          color: above,
          child: SizedBox.expand(key: _top),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> expectCorners() async {
      final left = tester.getTopLeft(find.byKey(_top)).dx;
      expect(left, inInclusiveRange(20, size.width - 80));
      expect(
        tester.layers.whereType<ClipRSuperellipseLayer>().where(
          (layer) => layer.clipRSuperellipse!.right > size.width,
        ),
        isEmpty,
      );
      for (final y in [2.0, size.height - 2]) {
        final corner = await _pixelAt(tester, Offset(left + 2, y));
        expect(corner.b, lessThan(0.1));
        expect(corner.g, greaterThan(0.7));
        expect(await _pixelAt(tester, Offset(left + 75, y)), above);
      }
      expect(await _pixelAt(tester, Offset(left + 2, size.height / 2)), above);
    }

    final gesture = await tester.startGesture(const Offset(100, 300));
    await gesture.moveBy(const Offset(31, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    await expectCorners();
    await gesture.moveBy(const Offset(230, 0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.layers.whereType<ClipRSuperellipseLayer>(), isEmpty);
    for (final y in [1.0, size.height - 1]) {
      expect((await _pixelAt(tester, Offset(1, y))).b, greaterThan(0.5));
      expect((await _pixelAt(tester, Offset(75, y))).b, lessThan(0.1));
    }
    final beside = await _pixelAt(tester, Offset(1, size.height / 2));
    expect(beside.b, lessThan(0.1));
    await gesture.moveBy(const Offset(-355, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(await _pixelAt(tester, const Offset(2, 2)), above);

    navKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await expectCorners();
    await tester.pumpAndSettle();
    expect(find.byKey(_top), findsNothing);
  });

  testWidgets('a page keeps its corners filled as another sets off over it', (
    tester,
  ) async {
    final navKey = GlobalKey<NavigatorState>();
    const size = Size(412, 892);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: size,
          devicePixelRatio: 2,
          displayCornerRadii: BorderRadius.all(Radius.circular(40)),
        ),
        child: HostApp(
          navigatorKey: navKey,
          home: const ColoredBox(
            color: Color(0xFF00FF00),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    final route = CardPageRoute<void>(builder: (_) => const SizedBox.expand());
    navKey.currentState!.push(route);
    await tester.pump();
    expect(route.animation!.value, 0);
    final points = [
      for (final x in [1.0, size.width - 1])
        for (final y in [1.0, size.height - 1]) Offset(x, y),
    ];
    final atRest = [for (final point in points) await _pixelAt(tester, point)];
    for (var frame = 0; route.animation!.value == 0; frame++) {
      expect(frame, lessThan(5), reason: 'the push never sets off');
      await tester.pump(const Duration(milliseconds: 4));
    }
    for (final (index, point) in points.indexed) {
      expect(atRest[index].a, 1, reason: 'corner $point is see-through');
      // The page coming in is over the trailing corners by now.
      if (point.dx > size.width / 2) {
        continue;
      }
      final moving = await _pixelAt(tester, point);
      for (final (before, after) in [
        (atRest[index].r, moving.r),
        (atRest[index].g, moving.g),
        (atRest[index].b, moving.b),
      ]) {
        expect(after, closeTo(before, 0.05), reason: 'corner $point jumps');
      }
    }
    await tester.pumpAndSettle();
  });
}
