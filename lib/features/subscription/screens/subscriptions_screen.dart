import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../widgets/amount_text.dart';
import '../../../widgets/icon_tile.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../models/subscription.dart';
import '../providers/subscription_providers.dart';
import '../widgets/subscription_actions.dart';
import 'subscription_form_screen.dart';

class SubscriptionsScreen extends ConsumerWidget {
  const SubscriptionsScreen({super.key});

  void _open(BuildContext context, [Subscription? s]) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => SubscriptionFormScreen(initial: s)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = context.colors.muted;
    final userId = ref.watch(currentUserProvider).value?.id;
    final subs = userId == null ? null : ref.watch(subscriptionsProvider(userId));
    final walletNames = {
      for (final w in (userId == null ? null : ref.watch(walletsProvider(userId)).value) ?? const []) w.id: w.name,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.tr(context, 'sub_title')),
        actions: [
          IconButton(
            tooltip: ref.tr(context, 'sub_add'),
            icon: const Icon(PhRegular.plus),
            onPressed: () => _open(context),
          ),
        ],
      ),
      body: subs == null
          ? const SizedBox.shrink()
          : subs.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(padding: const EdgeInsets.all(24), child: Text('$e')),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(PhRegular.repeat, size: 40, color: muted),
                          const SizedBox(height: 12),
                          Text(ref.tr(context, 'sub_empty_title'), style: theme.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text(
                            ref.tr(context, 'sub_empty_body'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _open(context),
                            icon: const Icon(PhBold.plus, size: 18),
                            label: Text(ref.tr(context, 'sub_add')),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final active = list.where((s) => s.active).toList();
                final perMonth = active.fold<double>(0, (t, s) => t + s.perMonth);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ref.tr(context, 'sub_per_month_total'),
                                    style: theme.textTheme.labelLarge?.copyWith(color: muted),
                                  ),
                                  AmountText(
                                    perMonth.roundToDouble(),
                                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              ref.tr(context, 'sub_count').replaceAll('{n}', '${active.length}'),
                              style: theme.textTheme.labelLarge?.copyWith(color: muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final s in list)
                            ListTile(
                              onTap: () => _open(context, s),
                              leading: IconTile(PhRegular.repeat, color: s.active ? theme.colorScheme.primary : muted),
                              title: Text(s.name, style: TextStyle(color: s.active ? null : muted)),
                              subtitle: Text(
                                [
                                  ref.tr(context, 'sub_${s.interval.name}'),
                                  if (walletNames[s.walletId] != null) walletNames[s.walletId]!,
                                ].join(' · '),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  AmountText(
                                    s.amount,
                                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    dueLabel(ref, context, s),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: s.active && s.daysLeft(DateTime.now()) <= 1
                                          ? context.colors.expense
                                          : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
