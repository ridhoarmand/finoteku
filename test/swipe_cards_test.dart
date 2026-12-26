import 'package:finoteku/features/home/widgets/swipe_cards.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const two = [Card(child: Text('A')), Card(child: Text('B\nB\nB'))];
  Future<void> show(WidgetTester t, List<Widget> cards, {double scale = 1, bool still = false, bool reader = false}) => t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale), disableAnimations: still, accessibleNavigation: reader),
        child: Scaffold(body: ListView(children: [SwipeCards(children: cards)])),
      ),
    ),
  );

  // the card at the left edge, and that the wide dot agrees with it
  void expectCard(WidgetTester t, int i) {
    final shown = [
      for (final e in find.byType(Card).evaluate())
        if ((e.renderObject! as RenderBox).localToGlobal(Offset.zero).dx.abs() < 0.5) e.widget,
    ];
    expect(shown, [two[i]]);
    double dot(int d) => t.getSize(find.byKey(ValueKey('dot-$d'))).width;
    expect(dot(i), greaterThan(dot(1 - i)));
  }

  Future<void> swipe(WidgetTester t, double dx) async {
    await t.fling(find.byType(SwipeCards), Offset(dx, 0), 1000);
    await t.pumpAndSettle();
  }

  testWidgets('swipes loop both ways; cards are equally tall', (t) async {
    await show(t, two, scale: 2);
    expect(t.getSize(find.byType(Card).at(0)).height, t.getSize(find.byType(Card).at(1)).height);
    expectCard(t, 0);
    for (final (dx, card) in [(-300.0, 1), (-300.0, 0), (300.0, 1), (300.0, 0), (300.0, 1)]) {
      await swipe(t, dx);
      expectCard(t, card);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('moves on by itself, round and round', (t) async {
    await show(t, two);
    for (final card in [1, 0, 1, 0]) {
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expectCard(t, card);
    }
  });

  testWidgets('waits while a finger is on it', (t) async {
    await show(t, two);
    final finger = await t.startGesture(t.getCenter(find.byType(SwipeCards)));
    await t.pump(const Duration(seconds: 12));
    await t.pumpAndSettle();
    expectCard(t, 0);
    await finger.up();
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expectCard(t, 1);
  });

  testWidgets('system animations off: still goes round, without sliding', (t) async {
    await show(t, two, still: true);
    for (final card in [1, 0, 1]) {
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250)); // the dot
      expectCard(t, card);
    }
  });

  testWidgets('stays put for a screen reader', (t) async {
    await show(t, two, reader: true);
    await t.pump(const Duration(seconds: 12));
    await t.pumpAndSettle();
    expectCard(t, 0);
  });

  testWidgets('one card: no dots; none: nothing', (t) async {
    await show(t, const [Card(child: Text('A'))]);
    expect(find.text('A'), findsOneWidget);
    expect(find.byKey(const ValueKey('dot-0')), findsNothing);
    await show(t, const []);
    expect(find.byType(Card), findsNothing);
  });
}
