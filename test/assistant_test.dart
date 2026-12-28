import 'package:finoteku/features/assistant/assistant_screen.dart';
import 'package:finoteku/features/assistant/connected_apps.dart';
import 'package:finoteku/models/agent_training_model.dart';
import 'package:finoteku/services/agent_training_service.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:finoteku/widgets/inline_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _grants =
    '[{"client":{"id":"c1","name":"Claude"},"scopes":["email"],"granted_at":"2026-12-01T03:00:00Z"},'
    '{"client":{"id":"m1","name":"Muse"},"scopes":["email"],"granted_at":"2026-12-28T15:29:58Z"}]';

void main() {
  test('grants: newest first, signed in as the user; disconnect names the client', () async {
    final seen = <http.Request>[];
    final service = ConnectedAppsService(
      () async => 'jwt',
      MockClient((r) async {
        seen.add(r);
        return http.Response(r.method == 'GET' ? _grants : '', r.method == 'GET' ? 200 : 204);
      }),
    );
    expect((await service.list()).map((a) => a.name), ['Muse', 'Claude']);
    await service.disconnect('m1');
    expect(seen.map((r) => '${r.method} ${r.url.path}?${r.url.query}'), [
      'GET /auth/v1/user/oauth/grants?',
      'DELETE /auth/v1/user/oauth/grants?client_id=m1',
    ]);
    expect(seen.every((r) => r.headers['Authorization'] == 'Bearer jwt'), isTrue);
  });

  test('grants: a refused request and a signed-out user are errors, not an empty list', () async {
    final refused = ConnectedAppsService(() async => 'jwt', MockClient((_) async => http.Response('{}', 403)));
    await expectLater(refused.list(), throwsException);
    final signedOut = ConnectedAppsService(() async => null, MockClient((_) async => http.Response('[]', 200)));
    await expectLater(signedOut.list(), throwsException);
  });

  Future<void> pump(WidgetTester t, MockClient client) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360, 1600); // a small phone, tall enough to build everything
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final at = DateTime(2026);
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          connectedAppsServiceProvider.overrideWithValue(ConnectedAppsService(() async => 'jwt', client)),
          agentTrainingServiceProvider.overrideWithValue(_Rules()),
          agentTrainingListProvider.overrideWith(
            (_) async => [
              AgentTraining(
                id: 'r',
                userId: 'u',
                trainingType: 'system_instruction',
                instructionText: 'Parkir selalu pakai tunai',
                createdAt: at,
                updatedAt: at,
              ),
            ],
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const AssistantScreen()),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.textContaining('ai_'), findsNothing); // no missing text
  }

  testWidgets('screen: what is connected, the address, the rules; disconnect asks first', (t) async {
    final deleted = <String?>[];
    await pump(
      t,
      MockClient((r) async {
        if (r.method == 'DELETE') deleted.add(r.url.queryParameters['client_id']);
        return http.Response(r.method == 'GET' ? (deleted.isEmpty ? _grants : '[]') : '', 200);
      }),
    );
    expect(find.text('Muse'), findsOneWidget);
    expect(find.text(mcpUrl), findsOneWidget);
    expect(find.text('Parkir selalu pakai tunai'), findsOneWidget);

    await t.tap(find.descendant(of: find.widgetWithText(ListTile, 'Muse'), matching: find.byType(TextButton)));
    await t.pumpAndSettle();
    expect(deleted, isEmpty);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await t.pumpAndSettle();
    expect(deleted, ['m1']);
    expect(find.widgetWithText(ListTile, 'Muse'), findsNothing);
  });

  testWidgets('screen: a failed load offers a retry', (t) async {
    await pump(t, MockClient((_) async => http.Response('', 500)));
    expect(find.byType(InlineError), findsOneWidget);
  });
}

class _Rules implements AgentTrainingService {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}
