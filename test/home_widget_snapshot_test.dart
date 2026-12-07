import 'package:finoteku/models/category.dart';
import 'package:finoteku/models/ledger_entry.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:finoteku/services/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEntry e(String wallet, double signed, int day, {String? cat, String? notes, String? transfer}) => LedgerEntry(
  entryId: '$wallet$signed$day', userId: 'u', walletId: wallet, categoryId: cat, amount: signed.abs(),
  signedAmount: signed, date: DateTime(2026, 12, day), notes: notes,
  kind: transfer == null ? 'transaction' : 'transfer_out', transferId: transfer,
);

final t0 = DateTime(2026);
Wallet w(String id, double balance, {bool hidden = false}) =>
    Wallet(id: id, userId: 'u', name: id, balance: balance, isHidden: hidden, createdAt: t0, updatedAt: t0);

void main() {
  final wallets = [w('bca', 1000), w('cash', 200), w('old', 50, hidden: true)];
  final categories = [
    Category(id: 'makan', userId: 'u', name: 'Makanan', type: CategoryType.expense, createdAt: t0, updatedAt: t0),
    Category(id: 'gaji', userId: 'u', name: 'Gaji', type: CategoryType.income, createdAt: t0, updatedAt: t0),
  ];

  test('month totals leave transfers out; balance counts visible wallets', () {
    final s = widgetSnapshot(
      month: [e('bca', -100, 5), e('cash', 500, 3), e('bca', -40, 4, transfer: 't1'), e('old', -10, 2)],
      latest: const [],
      wallets: wallets,
      categories: categories,
    );
    expect((s.monthIncome, s.monthExpense, s.balance), (500.0, 110.0, 1200.0));
  });

  test('three newest transactions, no transfers, titled by note else category', () {
    final s = widgetSnapshot(
      month: const [],
      latest: [
        e('bca', -40, 7, transfer: 't1'),
        e('cash', -25, 7, cat: 'makan', notes: '  Kopi susu '),
        e('bca', 500, 6, cat: 'gaji'),
        e('bca', -30, 5, cat: 'makan'),
        e('bca', -9, 4, cat: 'makan'),
      ],
      wallets: wallets,
      categories: categories,
    );
    expect(s.recent.map((t) => (t.title, t.signed)), [('Kopi susu', -25.0), ('Gaji', 500.0), ('Makanan', -30.0)]);
    expect(s.lastEntry, DateTime(2026, 12, 7)); // the transfer counts as recording
  });

  test('nothing recorded yet', () {
    final s = widgetSnapshot(month: const [], latest: const [], wallets: wallets, categories: categories);
    expect(s.recent, isEmpty);
    expect((s.lastEntry, s.monthExpense), (null, 0.0));
  });
}
