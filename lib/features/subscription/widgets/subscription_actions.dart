import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../transaction/providers/transaction_providers.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../models/subscription.dart';
import '../providers/subscription_providers.dart';

/// "Jatuh tempo hari ini" / "3 hari lagi" / "Lewat 2 hari".
String dueLabel(WidgetRef ref, BuildContext context, Subscription s) {
  final n = s.daysLeft(DateTime.now());
  if (!s.active) return ref.tr(context, 'sub_paused');
  return switch (n) {
    0 => ref.tr(context, 'sub_due_today'),
    1 => ref.tr(context, 'sub_due_tomorrow'),
    < 0 => ref.tr(context, 'sub_overdue').replaceAll('{n}', '${-n}'),
    _ => ref.tr(context, 'sub_due_in').replaceAll('{n}', '$n'),
  };
}

/// Records (or skips) a due subscription, then refreshes everything it touched.
Future<void> recordSubscription(WidgetRef ref, BuildContext context, Subscription s, {bool skip = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  final done = ref.tr(context, skip ? 'sub_skipped' : 'sub_recorded').replaceAll('{name}', s.name);
  try {
    await ref.read(subscriptionServiceProvider).record(s.id, skip: skip);
    HapticFeedback.lightImpact();
    ref.read(subscriptionRefreshProvider.notifier).bump();
    if (!skip) {
      refreshTransactionProviders(ref);
      refreshWalletProviders(ref);
    }
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
}
