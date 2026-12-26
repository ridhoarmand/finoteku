import '../../models/ledger_entry.dart';
import '../../models/wallet.dart';
import '../../utils/wallet_icon_helper.dart';

/// A transaction read from a bank or e-wallet notification (Offer in OfferRules.kt).
class NotifOffer {
  final DateTime time;
  final String name; // "BCA"
  final String slug; // its logo, see [walletFor]
  final int amount;
  final bool? out; // null: the text did not say clearly
  final String? merchant;
  final String? toName; // set: a transfer into this wallet
  final String? toSlug;
  final String text;
  final String state;

  const NotifOffer({
    required this.time,
    required this.name,
    required this.slug,
    required this.amount,
    this.out,
    this.merchant,
    this.toName,
    this.toSlug,
    this.text = '',
    this.state = 'offered',
  });

  factory NotifOffer.fromJson(Map<String, dynamic> j) => NotifOffer(
    time: DateTime.fromMillisecondsSinceEpoch(j['time'] as int),
    name: j['name'] as String,
    slug: j['slug'] as String,
    amount: j['amount'] as int,
    out: j['out'] as bool?,
    merchant: j['merchant'] as String?,
    toName: j['toName'] as String?,
    toSlug: j['toSlug'] as String?,
    text: j['text'] as String? ?? '',
    state: j['state'] as String? ?? 'offered',
  );

  bool get isTransfer => toSlug != null;
}

/// The one wallet that fits: by logo, else by name. Null when none or several do, so the
/// user picks instead of the money landing in the wrong wallet.
Wallet? walletFor(String slug, String name, List<Wallet> wallets) {
  final open = wallets.where((w) => !w.isHidden && w.isMoney).toList();
  final byLogo = open.where((w) => WalletIconHelper.logoFor(w.icon)?.slug == slug).toList();
  if (byLogo.isNotEmpty) return byLogo.length == 1 ? byLogo.single : null;
  final word = RegExp('\\b${RegExp.escape(name)}\\b', caseSensitive: false);
  final byName = open.where((w) => word.hasMatch(w.name)).toList();
  return byName.length == 1 ? byName.single : null;
}

/// Something with this amount and direction was already recorded that day (by hand or the bot).
bool alreadyRecorded(NotifOffer o, List<LedgerEntry> entries) => entries.any(
  (e) =>
      e.date.year == o.time.year &&
      e.date.month == o.time.month &&
      e.date.day == o.time.day &&
      e.amount.round() == o.amount &&
      (o.isTransfer || o.out == null || (e.signedAmount < 0) == o.out),
);
