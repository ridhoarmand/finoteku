import 'package:finoteku/features/home/widgets/swipe_cards.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester t, List<Widget> cards, {double scale = 1}) => t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: ListView(children: [SwipeCards(children: cards)])),
      ),
    ),
  );
  double dot(WidgetTester t, int i) => t.getSize(find.byKey(ValueKey('dot-$i'))).width;

  testWidgets('a swipe snaps to the next card and moves the dot', (t) async {
    await show(t, const [Card(child: Text('A')), Card(child: Text('B\nB\nB'))], scale: 2);
    expect(t.getSize(find.byType(Card).first).height, t.getSize(find.byType(Card).last).height);
    final first = dot(t, 0);
    expect(first, greaterThan(dot(t, 1)));
    await t.fling(find.text('A'), const Offset(-300, 0), 1000);
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(Card).last).dx, 0);
    expect(dot(t, 1), first);
    expect(t.takeException(), isNull);
  });

  testWidgets('one card: no dots; none: nothing', (t) async {
    await show(t, const [Card(child: Text('A'))]);
    expect(find.text('A'), findsOneWidget);
    expect(find.byKey(const ValueKey('dot-0')), findsNothing);
    await show(t, const []);
    expect(find.byType(Card), findsNothing);
  });
}
