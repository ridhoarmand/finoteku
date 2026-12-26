import 'dart:convert';

import 'package:finoteku/features/notif_reader/notif_reader_screen.dart';
import 'package:finoteku/models/app_update_model.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Covers both APKs; the second: flutter test --dart-define=NOTIF_READER=true test/notif_reader_screen_test.dart
void main() {
  testWidgets('settings page', (t) async {
    SharedPreferences.setMockInitialValues({});
    final saved = <String, Object?>{'notif_window': true};
    final calls = <String>[];
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('home_widget'), (c) async {
      final a = c.arguments as Map;
      if (c.method == 'saveWidgetData') saved[a['id'] as String] = a['data'];
      return c.method == 'getWidgetData' ? saved[a['id']] ?? a['defaultValue'] : true;
    });
    m.setMockMethodCallHandler(const MethodChannel('finoteku/notif_reader'), (c) async {
      calls.add(c.method);
      return switch (c.method) {
        'status' => {'listener': false, 'overlay': false},
        'apps' => [{'slug': 'bca', 'name': 'BCA'}, {'slug': 'gopay', 'name': 'GoPay'}],
        'log' => jsonEncode([
          {'time': 0, 'name': 'BCA', 'slug': 'bca', 'amount': 50000, 'out': true, 'merchant': 'KOPI', 'state': 'offered'},
          {'time': 0, 'name': 'BCA', 'slug': 'bca', 'amount': 75000, 'out': true, 'toName': 'GoPay', 'toSlug': 'gopay', 'state': 'opened'},
          {'time': 0, 'name': 'DANA', 'slug': 'dana', 'amount': 9000, 'state': 'unknown'},
        ]),
        _ => null,
      };
    });
    t.view.physicalSize = const Size(360, 3000); // a small phone, tall enough to build every row
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(child: MaterialApp(theme: AppTheme.light(), home: const NotifReaderScreen())));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.textContaining('nr_'), findsNothing); // no missing text

    if (!hasNotifReader) {
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(calls, isEmpty);
      return;
    }
    expect(find.textContaining('50.000'), findsOneWidget);
    expect(find.textContaining('BCA → GoPay'), findsOneWidget);
    await t.tap(find.byType(Switch).first); // turning it on asks for the missing access
    await t.pumpAndSettle();
    expect(saved['notif_on'], true);
    expect(calls, contains('openListener'));
    await t.tap(find.widgetWithText(SwitchListTile, 'GoPay'));
    await t.pumpAndSettle();
    expect(saved['notif_off_apps'], 'gopay');
  });
}
