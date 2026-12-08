import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/state/balance_visibility_provider.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/wallet.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../utils/currency_formatter.dart';
import '../../../widgets/amount_text.dart';
import '../../../widgets/icon_tile.dart';
import '../../category/providers/category_providers.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/providers/subscription_providers.dart';
import '../../subscription/screens/subscription_form_screen.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../../transaction/providers/transaction_providers.dart';
import '../../transaction/screens/add_edit_transaction_screen.dart';
import '../../transaction/widgets/ledger_list.dart';
import '../providers/wallet_providers.dart';
import '../wallet_style.dart';
import '../widgets/wallet_card.dart';

/// Balance at the end of each of the last [days] days (oldest first), walking back
/// from [balanceNow] through the wallet's own entries (transfers included: they move
/// its money too). Same opening-balance shortcut as [dayBalances].
List<double> dailyBalances(List<LedgerEntry> entries, String walletId, double balanceNow, DateTime today, int days) {
  final net = <DateTime, double>{};
  for (final e in entries) {
    if (e.walletId != walletId) continue;
    final d = DateTime(e.date.year, e.date.month, e.date.day);
    net[d] = (net[d] ?? 0) + e.signedAmount;
  }
  final out = List<double>.filled(days, 0);
  var running = balanceNow;
  for (var i = days - 1; i >= 0; i--) {
    out[i] = running;
    running -= net[DateTime(today.year, today.month, today.day - (days - 1 - i))] ?? 0;
  }
  return out;
}

/// One wallet's page: its card, what to do with it, how its balance moved, this
/// month in and out, its recurring costs (bank admin fee, subscriptions) and history.
class WalletDetailScreen extends ConsumerWidget {
  final String userId;
  final String walletId;
  final void Function(String action) onAction; // edit / hide / delete, as on the list

  const WalletDetailScreen({super.key, required this.userId, required this.walletId, required this.onAction});

  static const _days = 30;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = context.colors.muted;
    String tr(String k) => ref.tr(context, k);

    final wallets = ref.watch(walletsProvider(userId)).value ?? const <Wallet>[];
    final w = wallets.where((x) => x.id == walletId).firstOrNull;
    if (w == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    final from = today.subtract(const Duration(days: _days));
    final args = (
      userId: userId,
      walletId: walletId,
      startDate: from.isBefore(monthStart) ? from : monthStart,
      endDate: null,
    );
    final ledgerAsync = ref.watch(ledgerEntriesProvider(args));
    final categories = ref.watch(categoriesAllProvider(userId)).value ?? const [];
    final subs = (ref.watch(subscriptionsProvider(userId)).value ?? const <Subscription>[])
        .where((s) => s.walletId == walletId)
        .toList();
    final visible = ref.watch(balanceVisibilityProvider);
    final color = walletColorOf(w);

    void act(String action) {
      if (action == 'delete') Navigator.of(context).pop(); // the page goes with the wallet
      onAction(action);
    }

    void openSub([Subscription? s]) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SubscriptionFormScreen(
          initial: s,
          walletId: w.id,
          // a bank with nothing recurring yet: most likely its monthly admin fee
          name: s == null && subs.isEmpty && w.type == WalletType.bank ? '${tr('wallet_admin_name')} ${w.name}' : null,
        ),
      ),
    );

    final entries = ledgerAsync.value ?? const <LedgerEntry>[];
    double sum(bool income) => entries
        .where((e) => e.transferId == null && !e.date.isBefore(monthStart) && (e.signedAmount >= 0) == income)
        .fold<double>(0, (s, e) => s + e.amount);
    final sign = w.isCredit ? -1 : 1; // a card's line shows what is owed
    final series = [for (final b in dailyBalances(entries, walletId, w.balance, today, _days)) b * sign];
    final change = series.last - series.first;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        WalletCard(wallet: w, onAction: act),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => AddEditTransactionScreen(wallet: w))),
                icon: const Icon(PhBold.plus, size: 18),
                label: Text(tr('wallet_quick_add')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => act('edit'),
                icon: const Icon(PhRegular.pencilSimple, size: 18),
                label: Text(tr('edit')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (ledgerAsync.hasValue)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(w.isCredit ? 'wallet_bill_30d' : 'wallet_balance_30d'),
                          style: theme.textTheme.labelLarge?.copyWith(color: muted),
                        ),
                      ),
                      if (change != 0 && visible)
                        Text(
                          '${change > 0 ? '▲' : '▼'} ${CurrencyFormatter.format(change.abs(), w.currency)}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            // more balance is good; more bill is not
                            color: (change > 0) != w.isCredit ? context.colors.income : context.colors.expense,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 72,
                    width: double.infinity,
                    child: CustomPaint(painter: _Line(series, color)),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _Stat(label: tr('income'), amount: sum(true), color: context.colors.income, hidden: !visible),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Stat(label: tr('expense'), amount: sum(false), color: context.colors.expense, hidden: !visible),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text(tr('wallet_recurring'), style: theme.textTheme.titleMedium)),
            TextButton.icon(onPressed: openSub, icon: const Icon(PhBold.plus, size: 16), label: Text(tr('add'))),
          ],
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: subs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      IconTile(PhRegular.repeat, color: color),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          tr(w.type == WalletType.bank ? 'wallet_admin_hint' : 'wallet_recurring_hint'),
                          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final s in subs)
                      ListTile(
                        onTap: () => openSub(s),
                        leading: IconTile(PhRegular.repeat, color: s.active ? color : muted),
                        title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${tr('sub_${s.interval.name}')} · ${dueLabel(ref, context, s)}'),
                        trailing: AmountText(s.amount, style: theme.textTheme.titleSmall),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        Text(tr('wallet_history'), style: theme.textTheme.titleMedium),
        if (ledgerAsync.isLoading && !ledgerAsync.hasValue)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (ledgerAsync.hasValue && entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              tr('wallet_no_history'),
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
          ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(w.name)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.read(transactionRefreshTriggerProvider.notifier).bump();
          refreshWalletProviders(ref);
        },
        child: LedgerList(
          entries: entries,
          categories: categories,
          wallets: wallets,
          balances: dayBalances(entries, wallets, walletId),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          header: header,
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final bool hidden;
  const _Stat({required this.label, required this.amount, required this.color, required this.hidden});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: context.colors.muted)),
          AmountText(
            amount,
            hidden: hidden,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
          ),
        ],
      ),
    ),
  );
}

/// The balance line with a soft fill under it; flat when nothing moved.
class _Line extends CustomPainter {
  final List<double> values;
  final Color color;
  _Line(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = hi - lo;
    Offset at(int i) => Offset(
      size.width * i / (values.length - 1),
      span == 0 ? size.height / 2 : size.height - 4 - (values[i] - lo) / span * (size.height - 8),
    );
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(values.length - 1), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Line old) => old.values != values || old.color != color;
}
