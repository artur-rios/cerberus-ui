/// What every notice of the application shows: its words beside an icon,
/// on a [NoticeCard].
library;

import 'package:cerberus_ui/shared/widgets/notice_card.dart';
import 'package:flutter/semantics.dart';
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

/// Expects a screen reader to be told [words] when they appear: in the
/// semantics tree, the node that holds them, or one above it, has the
/// live-region flag and carries the words themselves.
///
/// Turns semantics on for the check and off again, so a test that has not
/// turned them on can call it after the notice shows.
Future<void> expectAnnounced(WidgetTester tester, Finder words) async {
  final semantics = tester.ensureSemantics();
  try {
    await tester.pump();
    final said = switch (tester.widget(words)) {
      final Text text => text.data ?? text.textSpan!.toPlainText(),
      final SelectableText text => text.data ?? text.textSpan!.toPlainText(),
      final other => fail('$words is a ${other.runtimeType}, not words'),
    };
    SemanticsNode? node = tester.getSemantics(words);
    while (node != null &&
        !node.getSemanticsData().flagsCollection.isLiveRegion) {
      node = node.parent;
    }
    expect(node, isNotNull, reason: 'no live region holds $words');
    final data = node!.getSemanticsData();
    expect('${data.label}\n${data.value}', contains(said), reason: '$words');
  } finally {
    semantics.dispose();
  }
}
