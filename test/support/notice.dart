/// What every notice of the application shows: its words beside an icon,
/// on a [NoticeCard].
library;

import 'package:cerberus_ui/shared/widgets/notice_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A [Semantics] that announces its content when it changes.
final liveRegion = find.byWidgetPredicate(
  (widget) => widget is Semantics && (widget.properties.liveRegion ?? false),
);

/// Expects [words] on one [NoticeCard] that shows [icon] at its start, before
/// the words, and, unless [live] is false, the card inside a live region.
void expectNotice(
  WidgetTester tester,
  Finder words,
  IconData icon, {
  bool live = true,
}) {
  final card = find.ancestor(of: words, matching: find.byType(NoticeCard));
  expect(card, findsOneWidget, reason: '$words');
  final mark = find.descendant(of: card, matching: find.byIcon(icon));
  expect(mark, findsOneWidget, reason: '$words');
  expect(
    tester.getRect(mark).right,
    lessThanOrEqualTo(tester.getRect(words).left),
    reason: '$words',
  );
  if (live) {
    expect(
      find.ancestor(of: card, matching: liveRegion),
      findsOneWidget,
      reason: '$words',
    );
  }
}
