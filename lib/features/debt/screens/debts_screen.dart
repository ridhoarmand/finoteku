import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/state/balance_visibility_provider.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/wallet.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../widgets/amount_text.dart';
import '../../category/providers/category_providers.dart';
import '../../transaction/providers/transaction_providers.dart';
import '../../transaction/widgets/ledger_list.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../../wallet/widgets/wallet_card.dart';
import '../debt_service.dart';
import 'debt_form_screen.dart';

Future<void> _openForm(BuildContext context, DebtMove move, {Wallet? person, OldDebtTx? old}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => DebtFormScreen(move: move, person: person, old: old),
      ),
    );

/// Utang-piutang: who owes me and whom I owe, each person's remainder and due date,
/// and old "Utang/Piutang" transactions still to be moved to a person.
class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = context.colors.muted;
    String tr(String k) => ref.tr(context, k);
    final userId = ref.watch(currentUserProvider).value?.id;
    if (userId == null) return const Scaffold();
    final walletsAsync = ref.watch(walletsProvider(userId));
    final all = walletsAsync.value ?? const <Wallet>[];
    final people = sortPeople(all.where((w) => w.isDebt));
    final names = {for (final w in all) w.id: w.name};
    final old = ref.watch(oldDebtTransactionsProvider(userId)).value ?? const <OldDebtTx>[];
    final visible = ref.watch(balanceVisibilityProvider);
    final owedMe = people.where((p) => p.balance > 0).fold<double>(0, (s, p) => s + p.balance);
    final iOwe = people.where((p) => p.balance < 0).fold<double>(0, (s, p) => s - p.balance);
    final day = DateFormat('d MMM y', Localizations.localeOf(context).toLanguageTag());
    final today = DateUtils.dateOnly(DateTime.now());

    Widget total(String key, double v, Color c) => Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(key), style: theme.textTheme.labelMedium?.copyWith(color: muted)),
              AmountText(
                v,
                hidden: !visible,
                style: theme.textTheme.titleLarge?.copyWith(color: c),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(tr('debt_title'))),
      body: walletsAsync.isLoading && !walletsAsync.hasValue
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async => refreshAfterDebt(ref),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Row(
                    children: [
                      total('debt_total_owed_me', owedMe, context.colors.income),
                      const SizedBox(width: 12),
                      total('debt_total_i_owe', iOwe, context.colors.expense),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openForm(context, DebtMove.lend),
                          icon: const Icon(PhRegular.arrowUpRight, size: 18),
                          label: Text(tr('debt_lend')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openForm(context, DebtMove.borrow),
                          icon: const Icon(PhRegular.arrowDownLeft, size: 18),
                          label: Text(tr('debt_borrow')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (people.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Icon(PhRegular.handshake, size: 40, color: muted),
                          const SizedBox(height: 12),
                          Text(tr('debt_empty_title'), style: theme.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text(
                            tr('debt_empty_body'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                          ),
                        ],
                      ),
                    )
                  else
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final p in people)
                            ListTile(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => DebtPersonScreen(userId: userId, personId: p.id),
                                ),
                              ),
                              leading: CircleAvatar(
                                backgroundColor: (p.balance >= 0 ? context.colors.income : context.colors.expense)
                                    .withValues(alpha: p.balance == 0 ? 0.08 : 0.16),
                                child: Text(
                                  p.name.characters.first.toUpperCase(),
                                  style: TextStyle(color: p.balance == 0 ? muted : null, fontWeight: FontWeight.w700),
                                ),
                              ),
                              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                [
                                  tr(debtStateKey(p.balance)),
                                  if (p.balance != 0 && p.dueDate != null)
                                    tr('debt_due_on').replaceAll('{d}', day.format(p.dueDate!)),
                                ].join(' · '),
                                style: TextStyle(
                                  color: p.balance != 0 && p.dueDate != null && p.dueDate!.isBefore(today)
                                      ? context.colors.expense
                                      : muted,
                                ),
                              ),
                              trailing: p.balance == 0
                                  ? null
                                  : AmountText(
                                      p.balance.abs(),
                                      hidden: !visible,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        color: p.balance > 0 ? context.colors.income : context.colors.expense,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  if (old.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(tr('debt_old_title'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(tr('debt_old_body'), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                    const SizedBox(height: 8),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final t in old)
                            ListTile(
                              title: Text(
                                (t.notes?.trim().isNotEmpty ?? false) ? t.notes!.trim() : tr('debt_old_untitled'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text('${day.format(t.date)} · ${names[t.walletId] ?? '?'}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AmountText(
                                    t.expense ? -t.amount : t.amount,
                                    signed: true,
                                    tone: t.expense ? AmountTone.expense : AmountTone.income,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _openForm(context, t.expense ? DebtMove.lend : DebtMove.borrow, old: t),
                                    child: Text(tr('debt_move_old_short')),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// One person: what is left, settle buttons, due date, and everything that moved.
class DebtPersonScreen extends ConsumerWidget {
  final String userId;
  final String personId;
  const DebtPersonScreen({super.key, required this.userId, required this.personId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    String tr(String k) => ref.tr(context, k);
    final wallets = ref.watch(walletsProvider(userId)).value ?? const <Wallet>[];
    final p = wallets.where((w) => w.id == personId).firstOrNull;
    if (p == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    final ledger = ref.watch(
      ledgerEntriesProvider((userId: userId, walletId: personId, startDate: null, endDate: null)),
    );
    final entries = ledger.value ?? const <LedgerEntry>[];
    final day = DateFormat('EEEE, d MMMM y', Localizations.localeOf(context).toLanguageTag());

    Future<void> action(String a) async {
      if (a == 'edit') return _edit(context, ref, p);
      if (a == 'delete') return _delete(context, ref, p);
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        WalletCard(wallet: p, onAction: action),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                // the usual next step first: they pay me, or I pay them
                onPressed: () => _openForm(context, p.balance < 0 ? DebtMove.pay : DebtMove.receive, person: p),
                icon: const Icon(PhRegular.checkCircle, size: 18),
                label: Text(tr(p.balance < 0 ? 'debt_pay' : 'debt_receive')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _openForm(context, p.balance < 0 ? DebtMove.borrow : DebtMove.lend, person: p),
                icon: const Icon(PhBold.plus, size: 18),
                label: Text(tr(p.balance < 0 ? 'debt_borrow_more' : 'debt_lend_more')),
              ),
            ),
          ],
        ),
        if (p.dueDate != null && p.balance != 0)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(PhRegular.bell),
            title: Text(tr('debt_due')),
            subtitle: Text(day.format(p.dueDate!)),
          ),
        const SizedBox(height: 8),
        Text(tr('wallet_history'), style: theme.textTheme.titleMedium),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(p.name)),
      body: LedgerList(
        entries: entries,
        categories: ref.watch(categoriesAllProvider(userId)).value ?? const [],
        wallets: wallets,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        header: header,
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Wallet p) async {
    final name = TextEditingController(text: p.name);
    var due = p.dueDate;
    String tr(String k) => ref.tr(context, k);
    final day = DateFormat('d MMMM y', Localizations.localeOf(context).toLanguageTag());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(tr('debt_edit')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('debt_person')),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(PhRegular.bell),
                title: Text(tr('debt_due')),
                subtitle: Text(due == null ? tr('debt_due_none') : day.format(due!)),
                trailing: due == null
                    ? null
                    : IconButton(icon: const Icon(PhRegular.x, size: 18), onPressed: () => set(() => due = null)),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: c,
                    initialDate: due ?? now.add(const Duration(days: 30)),
                    firstDate: DateTime(now.year - 5),
                    lastDate: DateTime(now.year + 5),
                  );
                  if (d != null) set(() => due = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('save'))),
          ],
        ),
      ),
    );
    final newName = name.text.trim();
    name.dispose();
    if (ok != true || newName.isEmpty) return;
    try {
      await ref
          .read(walletRepositoryProvider)
          .updateWallet(
            p.id,
            userId,
            UpdateWalletRequest(
              name: newName,
              details: WalletDetails(type: WalletType.debt, dueDate: due),
            ),
          );
      refreshWalletProviders(ref);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Wallet p) async {
    String tr(String k) => ref.tr(context, k);
    // deleting a person deletes their transfers (cascade), which would put an open
    // loan's money back in my wallet: only a settled person can go
    if (p.balance != 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('debt_delete_unsettled'))));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(tr('debt_delete_confirm').replaceAll('{name}', p.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(walletRepositoryProvider).deleteWallet(p.id, userId);
      refreshAfterDebt(ref);
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
