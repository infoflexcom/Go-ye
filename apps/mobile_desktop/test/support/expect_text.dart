import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// [expect] for a visible label that says *what was actually on screen* when it
/// fails.
///
/// A bare `expect(find.text('Month 2026-12'), findsOneWidget)` failing with
/// "Found 0 widgets" is nearly useless: it cannot tell a typo in the string
/// catalogue from a screen stuck on its error branch, and the two have nothing
/// in common. Dumping every [Text] the tree holds answers that in one line.
void expectText(String text, {String? because}) {
  final Finder finder = find.text(text);
  if (finder.evaluate().isNotEmpty) {
    expect(finder, findsOneWidget, reason: because);
    return;
  }
  final List<String> visible = find
      .byType(Text)
      .evaluate()
      .map((Element e) => (e.widget as Text).data ?? '<rich>')
      .toList();
  fail(
    'No text "$text" on screen (${because ?? 'no reason given'}).\n'
    'What the screen did show: ${visible.isEmpty ? '<nothing>' : visible.join(' | ')}',
  );
}

/// The same dump for a widget found by key, so a missing card explains itself.
void expectKey(Key key, {String? because}) {
  final Finder finder = find.byKey(key);
  if (finder.evaluate().isNotEmpty) {
    expect(finder, findsOneWidget, reason: because);
    return;
  }
  final List<String> visible = find
      .byType(Text)
      .evaluate()
      .map((Element e) => (e.widget as Text).data ?? '<rich>')
      .toList();
  fail(
    'No widget with key $key (${because ?? 'no reason given'}).\n'
    'What the screen did show: ${visible.isEmpty ? '<nothing>' : visible.join(' | ')}',
  );
}
