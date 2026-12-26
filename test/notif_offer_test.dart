import 'package:finoteku/features/notif_reader/i18n/strings.dart';
import 'package:finoteku/features/notif_reader/notif_offer.dart';
import 'package:finoteku/models/ledger_entry.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026);
Wallet w(String id, String name, {String? icon, bool hidden = false, WalletType type = WalletType.bank}) => Wallet(
  id: id, userId: 'u', name: name, balance: 0, currency: 'IDR', icon: icon, isHidden: hidden, type: type,
  createdAt: t0, updatedAt: t0,
);
LedgerEntry e(double signed, DateTime date) => LedgerEntry(
  entryId: '$signed$date', userId: 'u', walletId: 'w', categoryId: 'c', amount: signed.abs(), signedAmount: signed,
  date: date, kind: 'transaction',
);

void main() {
  test('wallet: by logo, else by whole word in the name; unsure stays empty', () {
    final bca = w('1', 'Tabungan', icon: 'assets/finlogos/bca.svg');
    expect(walletFor('bca', 'BCA', [bca, w('2', 'Cash')])?.id, '1');
    expect(walletFor('bca', 'BCA', [w('3', 'bca utama'), w('4', 'ABCA')])?.id, '3');
    expect(walletFor('bca', 'BCA', [bca, w('5', 'Gaji', icon: 'assets/finlogos/bca.svg')]), isNull);
    expect(walletFor('bca', 'BCA', [w('6', 'BCA', hidden: true), w('7', 'BCA', type: WalletType.debt)]), isNull);
  });

  test('already recorded: same day, amount and direction', () {
    final at = DateTime(2026, 12, 26, 9, 30);
    NotifOffer o({bool? out = true, String? to}) =>
        NotifOffer(time: at, name: 'BCA', slug: 'bca', amount: 50000, out: out, toSlug: to, toName: to);
    final day = DateTime(2026, 12, 26);
    expect(alreadyRecorded(o(), [e(-50000, day)]), isTrue);
    expect(alreadyRecorded(o(), [e(50000, day), e(-50001, day), e(-50000, DateTime(2026, 12, 25))]), isFalse);
    expect(alreadyRecorded(o(to: 'gopay'), [e(50000, day)]), isTrue);
  });

  test('reads what the phone side writes; missing keys are null', () {
    final o = NotifOffer.fromJson({'time': 0, 'name': 'BCA', 'slug': 'bca', 'amount': 1, 'text': 'x', 'state': 'unknown'});
    expect((o.out, o.merchant, o.isTransfer, o.state), (null, null, false, 'unknown'));
  });

  test('both languages have the same texts', () => expect(notifReaderStringsEn.keys, notifReaderStringsId.keys));
}
