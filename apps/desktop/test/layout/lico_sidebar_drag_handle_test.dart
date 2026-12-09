import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/frontend/shared/ui/lico_sidebar_drag_handle.dart';

Widget _wrap({required bool onRight, required ValueChanged<bool> onFlip}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 800,
        height: 400,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: LicoSidebarDragHandle(
                  sidebarOnRight: onRight,
                  onFlip: onFlip,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tapping the grip never jumps the sidebar side', (tester) async {
    final flips = <bool>[];
    await tester.pumpWidget(_wrap(onRight: true, onFlip: flips.add));
    await tester.tap(find.byType(LicoSidebarDragHandle));
    await tester.pump();
    expect(flips, isEmpty);
  });

  testWidgets(
    'tapping the grip opens the arrowed popover with both schematics',
    (tester) async {
      await tester.pumpWidget(_wrap(onRight: true, onFlip: (_) {}));
      expect(
        find.byKey(const Key('sidebar-placement-schematic-left')),
        findsNothing,
      );
      await tester.tap(find.byType(LicoSidebarDragHandle));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('sidebar-placement-schematic-left')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sidebar-placement-schematic-right')),
        findsOneWidget,
      );
    },
  );

  testWidgets('selecting the opposite schematic flips the side', (
    tester,
  ) async {
    final flips = <bool>[];
    await tester.pumpWidget(_wrap(onRight: true, onFlip: flips.add));
    await tester.tap(find.byType(LicoSidebarDragHandle));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sidebar-placement-schematic-left')));
    await tester.pump();
    expect(flips, [false]);
  });

  testWidgets('selecting the active schematic never flips', (tester) async {
    final flips = <bool>[];
    await tester.pumpWidget(_wrap(onRight: true, onFlip: flips.add));
    await tester.tap(find.byType(LicoSidebarDragHandle));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('sidebar-placement-schematic-right')),
    );
    await tester.pump();
    expect(flips, isEmpty);
  });

  testWidgets('dragging across the window midline flips the side', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flips = <bool>[];
    await tester.pumpWidget(_wrap(onRight: true, onFlip: flips.add));
    // A right-pinned sidebar flips once the pointer crosses the midline
    // travelling left.
    await tester.drag(
      find.byType(LicoSidebarDragHandle),
      const Offset(-500, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(flips, [false]);
  });

  testWidgets('short drags never flip the side', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flips = <bool>[];
    await tester.pumpWidget(_wrap(onRight: true, onFlip: flips.add));
    final center = tester.getCenter(find.byType(LicoSidebarDragHandle));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    expect(flips, isEmpty);
    await gesture.up();
  });

  testWidgets('the grip hides until hovered', (tester) async {
    await tester.pumpWidget(_wrap(onRight: true, onFlip: (_) {}));
    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 0);
  });
}
