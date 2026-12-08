import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/state/refresh_token.dart';
import '../../../services/supabase_service.dart';
import '../../../core/logging/logger.dart';
import '../models/subscription.dart';

class SubscriptionService {
  final SupabaseClient _db;
  SubscriptionService(this._db);

  Future<List<Subscription>> list(String userId) => _run('list', () async {
    final rows = await _db.from('subscriptions').select().eq('user_id', userId).order('next_date').order('id');
    return rows.map(Subscription.fromJson).toList();
  });

  Future<void> save(String userId, Subscription s, {String? id}) => _run('save', () async {
    final data = {...s.toJson(), 'user_id': userId};
    id == null
        ? await _db.from('subscriptions').insert(data)
        : await _db.from('subscriptions').update(data).eq('id', id).eq('user_id', userId);
  });

  Future<void> delete(String id) => _run('delete', () => _db.from('subscriptions').delete().eq('id', id));

  /// Records the due payment (or skips it) and moves the due date on, atomically.
  Future<void> record(String id, {bool skip = false}) =>
      _run('record', () => _db.rpc('record_subscription', params: {'p_id': id, 'p_skip': skip}));

  Future<T> _run<T>(String what, Future<T> Function() f) async {
    try {
      return await f();
    } catch (e, st) {
      AppLogger.e('subscription $what failed', error: e, stackTrace: st);
      throw mapException(e, st);
    }
  }
}

final subscriptionServiceProvider = Provider((ref) => SubscriptionService(ref.watch(supabaseProvider)));

final subscriptionRefreshProvider = refreshTokenProvider();

final subscriptionsProvider = FutureProvider.family<List<Subscription>, String>((ref, userId) {
  ref.watch(subscriptionRefreshProvider);
  return ref.watch(subscriptionServiceProvider).list(userId);
});
