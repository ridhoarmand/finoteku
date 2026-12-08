import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../utils/currency_formatter.dart';
import '../../../widgets/icon_tile.dart';
import '../providers/subscription_providers.dart';
import '../screens/subscription_form_screen.dart';
import 'subscription_actions.dart';

/// Beranda: subscriptions due today, overdue or due tomorrow, with "Catat" and "Lewati".
/// Hidden when nothing is due (or while loading / on error, e.g. before the SQL ran).
class DueSubscriptionsCard extends ConsumerWidget {
  final String userId;
  const DueSubscriptionsCard({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final due = (ref.watch(subscriptionsProvider(userId)).value ?? const [])
        .where((s) => s.active && s.daysLeft(now) <= 1)
        .toList();
    if (due.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = context.colors.muted;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final s in due)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    IconTile(PhRegular.repeat, color: context.colors.expense, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(
                            '${CurrencyFormatter.format(s.amount, 'IDR')} · ${dueLabel(ref, context, s)}',
                            style: theme.textTheme.bodySmall?.copyWith(color: muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // only once it is due; tomorrow's just reminds
                    if (s.daysLeft(now) <= 0) ...[
                      TextButton(
                        onPressed: () => recordSubscription(ref, context, s, skip: true),
                        child: Text(ref.tr(context, 'sub_skip')),
                      ),
                      FilledButton(
                        onPressed: s.recordable
                            ? () => recordSubscription(ref, context, s)
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  fullscreenDialog: true,
                                  builder: (_) => SubscriptionFormScreen(initial: s),
                                ),
                              ),
                        child: Text(ref.tr(context, 'sub_record')),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
