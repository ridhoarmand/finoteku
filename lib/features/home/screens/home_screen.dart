import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../top_spending.dart';
import '../../../models/category.dart';
import '../../subscription/widgets/due_subscriptions_card.dart';
import 'package:finoteku/features/budget/providers/budget_providers.dart';
import 'package:finoteku/features/budget/widgets/budget_summary_card.dart';
import 'package:finoteku/widgets/icon_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:finoteku/theme/ph_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import '../../../core/localization/app_localizations.dart';
import '../../../core/state/balance_visibility_provider.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/wallet.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/theme_provider.dart';
import '../../../routes/app_routes.dart';
import '../../wallet/wallet_style.dart';
import '../../../widgets/amount_text.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/user_avatar_widget.dart';
import '../../category/providers/category_providers.dart';
import '../../transaction/providers/transaction_providers.dart';
import '../../transaction/screens/add_edit_transaction_screen.dart';
import '../../transaction/widgets/ledger_list.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../../wallet/widgets/wallet_picker_sheet.dart';
import '../providers/home_providers.dart';
import '../widgets/swipe_cards.dart';

/// Greeting by local hour: pagi 04-10, siang 11-14, sore 15-17, malam otherwise.
String greetingKey(int hour) => switch (hour) {
  >= 4 && < 11 => 'greeting_morning',
  >= 11 && < 15 => 'greeting_afternoon',
  >= 15 && < 18 => 'greeting_evening',
  _ => 'greeting_night',
};

/// Beranda: the balance is the focal point, the month in one line, then the
/// latest activity grouped by day (DESIGN.md "Layout").
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _maxRows = 25;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = SupabaseService.currentUser;
    if (user == null) {
      return Scaffold(body: Center(child: Text(ref.tr(context, 'login_required_short'))));
    }
    final userId = user.id;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    final from = today.subtract(const Duration(days: 30));
    final rangeStart = from.isBefore(monthStart) ? from : monthStart;

    final selectedWalletId = ref.watch(selectedHomeWalletProvider);
    final walletsAsync = ref.watch(walletsProvider(userId));
    final ledgerArgs = (userId: userId, walletId: selectedWalletId, startDate: rangeStart, endDate: null);
    final ledgerAsync = ref.watch(ledgerEntriesProvider(ledgerArgs));
    final categoriesAsync = ref.watch(categoriesAllProvider(userId));

    Future<void> refresh() async {
      ref.read(transactionRefreshTriggerProvider.notifier).bump();
      refreshWalletProviders(ref);
      await ref.read(ledgerEntriesProvider(ledgerArgs).future).catchError((_) => <LedgerEntry>[]);
    }

    Future<void> addTransaction() async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddEditTransactionScreen()));
    }

    final wallets = walletsAsync.value ?? const <Wallet>[];
    final header = _HomeHeader(
      user: user,
      wallets: wallets,
      walletsAsync: walletsAsync,
      selectedWalletId: selectedWalletId,
      monthEntries: ledgerAsync.value?.where((e) => !e.date.isBefore(monthStart)).toList(),
      categories: categoriesAsync.value ?? const [],
    );

    Widget body;
    if (ledgerAsync.hasError || categoriesAsync.hasError) {
      body = ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          header,
          InlineError(onRetry: refresh),
        ],
      );
    } else if (!ledgerAsync.hasValue || !categoriesAsync.hasValue) {
      body = ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          header,
          const SizedBox(height: 48),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    } else {
      final entries = ledgerAsync.value!.take(_maxRows).toList();
      body = entries.isEmpty
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                header,
                _EmptyActivity(onAdd: addTransaction),
              ],
            )
          : LedgerList(
              entries: entries,
              categories: categoriesAsync.value!,
              wallets: wallets,
              balances: walletsAsync.hasValue ? dayBalances(ledgerAsync.value!, wallets, selectedWalletId) : null,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ref.tr(context, 'recent_transactions'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        // shorter than the default 48, which pushes the dates away from the title
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => context.go('/transaction'),
                        child: Text(ref.tr(context, 'see_all')),
                      ),
                    ],
                  ),
                ],
              ),
            );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(onRefresh: refresh, child: body),
      ),
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  final User? user;
  final List<Wallet> wallets;
  final AsyncValue<List<Wallet>> walletsAsync;
  final String? selectedWalletId;
  final List<LedgerEntry>? monthEntries;
  final List<Category> categories;

  const _HomeHeader({
    required this.categories,
    required this.user,
    required this.wallets,
    required this.walletsAsync,
    required this.selectedWalletId,
    required this.monthEntries,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = context.colors.muted;
    final visible = ref.watch(balanceVisibilityProvider);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final fullName = (user?.userMetadata?['full_name'] as String?)?.trim() ?? '';
    final firstName = fullName.split(RegExp(r'\s+')).first;
    final selected = wallets.where((w) => w.id == selectedWalletId).firstOrNull;
    // hidden wallets and credit cards are not part of "all wallets"; card bills show apart
    final balance = selected?.balance ?? wallets.where((w) => w.inTotal).fold<double>(0, (s, w) => s + w.balance);
    final owed = selected != null ? 0.0 : wallets.where((w) => !w.isHidden).fold<double>(0, (s, w) => s + w.owed);

    // white on the saturated accent in both themes, like the wallet cards
    const onCardStrong = Colors.white;
    final onCard = onCardStrong.withValues(alpha: 0.8);
    // one wallet picked: the card takes that wallet's colour, like pulling it out
    final accent = selected != null ? walletColorOf(selected) : ref.watch(accentProvider).light;
    final behind = wallets.where((w) => !w.isHidden && w.isMoney && w.id != selected?.id).take(2).toList();
    void flip(int step) {
      final deck = <String?>[null, ...wallets.where((w) => !w.isHidden && w.isMoney).map((w) => w.id)];
      final next = deck[(deck.indexOf(selectedWalletId) + step) % deck.length];
      HapticFeedback.selectionClick();
      final n = ref.read(selectedHomeWalletProvider.notifier);
      next == null ? n.clear() : n.select(next);
    }

    double sum(bool income) => (monthEntries ?? const <LedgerEntry>[])
        .where((e) => e.transferId == null && (e.signedAmount >= 0) == income)
        .fold<double>(0, (s, e) => s + e.amount);

    // only cards with something to show, so no swipe lands on an empty page
    final top = topSpending(monthEntries ?? const [], categories);
    final hasBudget = user != null && ref.watch(budgetMonthProvider(budgetKey(user!.id, DateTime.now()))).value != null;
    final summaries = [
      if (top.isNotEmpty) _TopSpending(top: top, hidden: !visible),
      if (hasBudget) BudgetSummaryCard(userId: user!.id),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        ref.tr(context, greetingKey(DateTime.now().hour)),
                        if (firstName.isNotEmpty) firstName,
                      ].join(', '),
                      style: theme.textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      DateFormat('EEEE, d MMMM', locale).format(DateTime.now()),
                      style: theme.textTheme.labelLarge?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: ref.tr(context, 'nav_account'),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.go('/account'),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: UserAvatarWidget(user: user, radius: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // The balance card is the one block in full accent colour: the number the app is about.
          // It is drawn like a card with the wallets peeking out behind it (tap: the wallets).
          GestureDetector(
            // swipe sideways to flip through Total and each wallet, like a deck of cards
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 200) flip(v < 0 ? 1 : -1);
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.95, end: 1.0).animate(a), child: c),
              ),
              child: KeyedSubtree(
                key: ValueKey(selectedWalletId),
                child: Material(
                  elevation: 3,
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(AppTheme.rBlock),
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accent, Color.lerp(accent, Colors.black, 0.4)!],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // wallet scope of the number below
                          InkWell(
                            borderRadius: BorderRadius.circular(AppTheme.rControl),
                            onTap: wallets.isEmpty
                                ? null
                                : () async {
                                    final pick = await showWalletPicker(
                                      context,
                                      wallets: wallets.where((w) => !w.isHidden && w.isMoney).toList(),
                                      selectedId: selectedWalletId,
                                    );
                                    if (pick == null) return;
                                    final n = ref.read(selectedHomeWalletProvider.notifier);
                                    pick.walletId == null ? n.clear() : n.select(pick.walletId);
                                  },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(PhRegular.wallet, size: 18, color: onCard),
                                  const SizedBox(width: 6),
                                  Text(
                                    selected?.name ?? ref.tr(context, 'total_balance'),
                                    style: theme.textTheme.titleSmall?.copyWith(color: onCard),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(PhRegular.caretDown, size: 16, color: onCard),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              const SizedBox(width: 4),
                              Flexible(
                                child: walletsAsync.isLoading && wallets.isEmpty
                                    ? SizedBox(
                                        height: 44,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: LinearProgressIndicator(color: onCardStrong),
                                        ),
                                      )
                                    : // rolls to the new number when a save changes it
                                      TweenAnimationBuilder<double>(
                                        tween: Tween(end: balance),
                                        duration: const Duration(milliseconds: 700),
                                        curve: Curves.easeOutCubic,
                                        builder: (_, v, _) => AmountText(
                                          v.roundToDouble(),
                                          hidden: !visible,
                                          style: theme.textTheme.displaySmall?.copyWith(color: onCardStrong),
                                        ),
                                      ),
                              ),
                              IconButton(
                                tooltip: ref.tr(context, visible ? 'hide_balance' : 'show_balance'),
                                onPressed: () => ref.read(balanceVisibilityProvider.notifier).toggle(),
                                icon: Icon(visible ? PhRegular.eye : PhRegular.eyeSlash, color: onCard),
                              ),
                            ],
                          ),
                          if (owed > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 2),
                              child: Row(
                                children: [
                                  Icon(PhRegular.creditCard, size: 16, color: onCard),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${ref.tr(context, 'wallet_owed_total')} ',
                                    style: theme.textTheme.bodySmall?.copyWith(color: onCard),
                                  ),
                                  AmountText(
                                    owed,
                                    hidden: !visible,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: onCardStrong,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final (i, w) in behind.indexed)
            GestureDetector(
              onTap: () => context.push(AppRoutes.manageWallets),
              child: Container(
                height: 8 - i * 2,
                margin: EdgeInsets.symmetric(horizontal: 14.0 + i * 12),
                decoration: BoxDecoration(
                  color: Color.lerp(walletColorOf(w), Colors.black, 0.25 + i * 0.15),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                ),
              ),
            ),
          if (monthEntries != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MonthStat(
                    label: ref.tr(context, 'income'),
                    amount: sum(true),
                    income: true,
                    hidden: !visible,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MonthStat(
                    label: ref.tr(context, 'expense'),
                    amount: sum(false),
                    income: false,
                    hidden: !visible,
                  ),
                ),
              ],
            ),
          ],
          if (user != null) DueSubscriptionsCard(userId: user!.id),
          if (summaries.isNotEmpty) ...[const SizedBox(height: 12), SwipeCards(children: summaries)],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// This month's income or expense: a tinted tile so the two read apart at a glance.
class _MonthStat extends ConsumerWidget {
  final String label;
  final double amount;
  final bool income;
  final bool hidden;

  const _MonthStat({required this.label, required this.amount, required this.income, required this.hidden});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hue = income ? context.colors.income : context.colors.expense;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            IconTile(income ? PhRegular.arrowDownLeft : PhRegular.arrowUpRight, color: hue, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$label · ${ref.tr(context, 'this_month')}',
                    style: theme.textTheme.bodySmall?.copyWith(color: context.colors.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  AmountText(
                    amount,
                    tone: income ? AmountTone.income : AmountTone.expense,
                    hidden: hidden,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// This month's biggest expense categories: one stacked bar and a legend with shares.
class _TopSpending extends ConsumerWidget {
  final List<SpendShare> top;
  final bool hidden;
  const _TopSpending({required this.top, required this.hidden});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = context.colors.muted;
    final hue = context.colors.expense;
    const alphas = [1.0, 0.62, 0.36];
    final rest = 1 - top.fold<double>(0, (s, t) => s + t.share);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/reports'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ref.tr(context, 'top_spending_title'), style: theme.textTheme.labelLarge?.copyWith(color: muted)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      for (final (i, t) in top.indexed)
                        Expanded(
                          flex: (t.share * 1000).round().clamp(1, 1000),
                          child: Container(color: hue.withValues(alpha: alphas[i])),
                        ),
                      if (rest > 0.001)
                        Expanded(
                          flex: (rest * 1000).round().clamp(1, 1000),
                          child: Container(color: muted.withValues(alpha: 0.2)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final (i, t) in top.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: hue.withValues(alpha: alphas[i]),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Text(
                        '${(t.share * 100).round()}%',
                        style: theme.textTheme.bodySmall?.copyWith(color: muted, fontFeatures: tabularFigures),
                      ),
                      const SizedBox(width: 10),
                      AmountText(
                        t.amount,
                        hidden: hidden,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyActivity extends ConsumerWidget {
  final VoidCallback onAdd;
  const _EmptyActivity({required this.onAdd});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(PhRegular.receipt, size: 40, color: context.colors.muted),
          const SizedBox(height: 12),
          Text(ref.tr(context, 'home_empty_title'), style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            ref.tr(context, 'home_empty_body'),
            style: theme.textTheme.bodyMedium?.copyWith(color: context.colors.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(PhBold.plus, size: 18),
            label: Text(ref.tr(context, 'record_transaction')),
          ),
        ],
      ),
    );
  }
}
