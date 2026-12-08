import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../models/wallet.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/wallet_icon_helper.dart';
import '../../../widgets/amount_text.dart';
import '../wallet_style.dart';

/// A wallet as a bank-card: its colour (picked, brand or type), logo, type, the
/// balance big at the bottom, and for a credit card the bill and limit left, for a
/// wallet with a target the progress.
class WalletCard extends ConsumerStatefulWidget {
  final Wallet wallet;
  final VoidCallback? onTap; // null on the wallet's own page
  final void Function(String action) onAction;

  const WalletCard({super.key, required this.wallet, this.onTap, required this.onAction});

  @override
  ConsumerState<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends ConsumerState<WalletCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final w = widget.wallet;
    final theme = Theme.of(context);
    final soft = Colors.white.withValues(alpha: 0.78);
    final small = theme.textTheme.labelMedium?.copyWith(color: soft);
    String tr(String k) => ref.tr(context, k);
    String rp(double v) => CurrencyFormatter.format(v, w.currency);

    final rows = <Widget>[];
    if (w.isCredit && w.creditLimit != null) {
      final left = w.creditLimit! - w.owed;
      rows.add(_Bar(value: w.owed / w.creditLimit!));
      rows.add(
        Text(
          [
            '${tr('wallet_limit_left')} ${rp(left)}',
            if (w.dueDay != null) tr('wallet_due_on').replaceAll('{d}', '${w.dueDay}'),
          ].join(' · '),
          style: small,
        ),
      );
    }
    if (w.targetAmount != null) {
      final reached = w.balance >= w.targetAmount!;
      final perMonth = targetPerMonth(w, DateTime.now());
      rows.add(_Bar(value: w.balance / w.targetAmount!));
      rows.add(
        Text(
          reached
              ? tr('wallet_target_reached')
              : [
                  tr('wallet_target_left').replaceAll('{x}', rp(w.targetAmount! - w.balance)),
                  if (perMonth != null) tr('wallet_target_per_month').replaceAll('{x}', rp(perMonth)),
                ].join(' · '),
          style: small,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      // flies between the list and the wallet's page
      child: Hero(
        tag: 'wallet-${w.id}',
        // shrinks a little while pressed, so the card feels like something you press
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: const Duration(milliseconds: 120),
          child: Material(
            elevation: 3, // edge shadow, so stacked cards read as separate cards
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(AppTheme.rBlock + 4),
            child: Ink(
              // a hidden wallet goes grey instead of faded, so its text stays readable
              decoration: BoxDecoration(
                gradient: walletGradient(
                  w.isHidden ? Color.lerp(walletColorOf(w), const Color(0xFF6B6B6B), 0.75)! : walletColorOf(w),
                ),
              ),
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: (v) => setState(() => _down = v),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 168),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 4, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            WalletIconHelper.buildIcon(w.icon, size: 34, color: Colors.white),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    w.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
                                  ),
                                  Row(
                                    children: [
                                      Icon(walletTypeIcon[w.type], size: 13, color: soft),
                                      const SizedBox(width: 4),
                                      Text(
                                        [
                                          tr(walletTypeKey(w.type)),
                                          if (w.currency != 'IDR') w.currency,
                                          if (w.isHidden) tr('wallet_hidden'),
                                        ].join(' · '),
                                        style: small,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            _Menu(wallet: w, onAction: widget.onAction),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Text(
                        tr(
                          w.isDebt
                              ? debtStateKey(w.balance)
                              : w.isCredit
                              ? 'wallet_bill'
                              : 'wallet_balance_label',
                        ),
                        style: small,
                      ),
                        AmountText(
                          w.isCredit ? w.owed : (w.isDebt ? w.balance.abs() : w.balance),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        for (final r in rows) Padding(padding: const EdgeInsets.only(top: 8, right: 12), child: r),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How a person's balance reads: they owe me, I owe them, or settled.
String debtStateKey(double balance) => balance > 0
    ? 'debt_owes_you'
    : balance < 0
    ? 'debt_you_owe'
    : 'debt_settled';

class _Bar extends StatelessWidget {
  final double value;
  const _Bar({required this.value});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1).toDouble(),
      minHeight: 6,
      color: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.22),
    ),
  );
}

class _Menu extends ConsumerWidget {
  final Wallet wallet;
  final void Function(String action) onAction;
  const _Menu({required this.wallet, required this.onAction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = Theme.of(context).colorScheme.error;
    PopupMenuItem<String> item(String value, IconData icon, String label, [Color? color]) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
    return PopupMenuButton<String>(
      icon: const Icon(PhRegular.dotsThreeVertical, color: Colors.white),
      onSelected: onAction,
      itemBuilder: (context) => [
        item('edit', PhRegular.pencilSimple, ref.tr(context, 'edit')),
        if (!wallet.isDebt)
          wallet.isHidden
              ? item('activate', PhRegular.eye, ref.tr(context, 'wallet_unhide'))
              : item('deactivate', PhRegular.eyeSlash, ref.tr(context, 'wallet_hide')),
        item('delete', PhRegular.trash, ref.tr(context, 'delete'), error),
      ],
    );
  }
}
