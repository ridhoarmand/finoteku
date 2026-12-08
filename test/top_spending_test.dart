import 'package:finoteku/features/home/top_spending.dart';
import 'package:finoteku/models/category.dart';
import 'package:finoteku/models/ledger_entry.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026);
LedgerEntry e(double signed, String? cat, {String? transfer}) => LedgerEntry(
  entryId: '$signed$cat', userId: 'u', walletId: 'w', categoryId: cat, amount: signed.abs(),
  signedAmount: signed, date: DateTime(2026, 12, 1), kind: transfer == null ? 'transaction' : 'transfer_out',
  transferId: transfer,
);
Category c(String id, String name, {String? parent}) =>
    Category(id: id, userId: 'u', name: name, type: CategoryType.expense, parentId: parent, createdAt: t0, updatedAt: t0);

void main() {
  test('sub-categories add into their parent; income and transfers do not count', () {
    final cats = [c('food', 'Makanan'), c('coffee', 'Kopi', parent: 'food'), c('rent', 'Kos'), c('fun', 'Hiburan')];
    final top = topSpending(
      [e(-300, 'food'), e(-100, 'coffee'), e(-500, 'rent'), e(-100, 'fun'), e(900, 'food'), e(-999, null, transfer: 't')],
      cats,
      n: 2,
    );
    expect(top.map((s) => (s.name, s.amount, s.share)), [('Kos', 500.0, 0.5), ('Makanan', 400.0, 0.4)]);
  });

  test('no expenses: empty', () => expect(topSpending([e(50, 'food')], const []), isEmpty));
}
