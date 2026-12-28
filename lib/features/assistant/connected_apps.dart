import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../services/supabase_service.dart';
import '../../utils/environment.dart';

/// Where assistants (Muse, Claude, ...) reach Finoteku.
const mcpUrl = '${Environment.supabaseUrl}/functions/v1/mcp';

/// An assistant the user signed in to Finoteku with.
class ConnectedApp {
  final String clientId;
  final String name;
  final DateTime since;
  const ConnectedApp(this.clientId, this.name, this.since);

  factory ConnectedApp.fromJson(Map<String, dynamic> json) {
    final client = json['client'] as Map<String, dynamic>;
    final name = (client['name'] as String? ?? '').trim();
    return ConnectedApp(client['id'] as String, name.isEmpty ? '?' : name, DateTime.parse(json['granted_at'] as String).toLocal());
  }
}

/// supabase_flutter has no call for OAuth grants yet, so this uses the endpoint that
/// supabase-js calls: GET and DELETE /auth/v1/user/oauth/grants.
class ConnectedAppsService {
  final Future<String?> Function() _token;
  final http.Client _http;
  ConnectedAppsService(this._token, [http.Client? client]) : _http = client ?? http.Client();

  Future<List<ConnectedApp>> list() async {
    final body = await _send('GET') as List;
    return [for (final g in body) ConnectedApp.fromJson(g as Map<String, dynamic>)]
      ..sort((a, b) => b.since.compareTo(a.since));
  }

  /// Ends the assistant's sessions. An access token it already holds lasts up to an hour more.
  Future<void> disconnect(String clientId) => _send('DELETE', {'client_id': clientId});

  Future<dynamic> _send(String method, [Map<String, String>? query]) async {
    final token = await _token();
    if (token == null) throw Exception('Not signed in');
    final request = http.Request(
      method,
      Uri.parse('${Environment.supabaseUrl}/auth/v1/user/oauth/grants').replace(queryParameters: query),
    )..headers.addAll({'apikey': Environment.supabaseAnonKey, 'Authorization': 'Bearer $token'});
    final response = await http.Response.fromStream(
      await _http.send(request),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode >= 300) throw Exception('HTTP ${response.statusCode}');
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }
}

final connectedAppsServiceProvider = Provider((ref) {
  final auth = ref.watch(supabaseProvider).auth;
  return ConnectedAppsService(() async {
    final session = auth.currentSession;
    if (session == null || !session.isExpired) return session?.accessToken;
    return (await auth.refreshSession()).session?.accessToken;
  });
});

final connectedAppsProvider = FutureProvider.autoDispose<List<ConnectedApp>>(
  (ref) => ref.watch(connectedAppsServiceProvider).list(),
);
