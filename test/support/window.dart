/// The test window: its size, a phone's keyboard and a larger text, each
/// put back when the test ends.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the test at [size] logical pixels, one device pixel each.
void useWindow(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// A phone 360 by 640 with its keyboard open, 300 px high, and the text
/// twice its size.
void usePhoneWithKeyboardAndLargeText(WidgetTester tester) {
  useWindow(tester, const Size(360, 640));
  tester.view.viewInsets = const FakeViewPadding(bottom: 300);
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The part of the window the keyboard leaves visible.
Rect visibleArea(WidgetTester tester) {
  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  return Rect.fromLTWH(
    0,
    0,
    size.width,
    size.height - view.viewInsets.bottom / view.devicePixelRatio,
  );
}

/// Scrolls [control] into view, and expects it inside what the keyboard
/// leaves visible, below the app bar.
Future<void> expectReachable(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  final rect = tester.getRect(control);
  final bar = tester.getRect(find.byType(AppBar));
  final visible = visibleArea(tester);
  expect(rect.top, greaterThanOrEqualTo(bar.bottom), reason: '$control');
  expect(rect.bottom, lessThanOrEqualTo(visible.bottom), reason: '$control');
}

/// Expects [control]'s tap target at least [BifrostSizes.minTarget] high,
/// as the test's platform, Android, is a touch one.
void expectTouchHigh(WidgetTester tester, Finder control) {
  expect(control, findsOneWidget);
  expect(
    tester.getSize(control).height,
    greaterThanOrEqualTo(BifrostSizes.minTarget),
    reason: '$control',
  );
}
