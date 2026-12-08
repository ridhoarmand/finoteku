import 'package:finoteku/features/debt/debt_service.dart';
import 'package:finoteku/features/subscription/bill_reminders.dart';
import 'package:finoteku/models/category.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime(2026);
Wallet person(String name, double balance, {DateTime? due}) => Wallet(
  id: '${name.hashCode.toRadixString(16).padLeft(8, '0')}-0000',
  userId: 'u',
  name: name,
  balance: balance,
  type: WalletType.debt,
  dueDate: due,
  createdAt: _t,
  updatedAt: _t,
);

void main() {
  test('a person is never part of the total or a wallet picker', () {
    final p = person('Budi', 200000);
    expect(p.inTotal, isFalse);
    expect(p.isMoney, isFalse);
    expect(p.owed, 0); // not a credit card bill
  });

  test('money direction: lend and pay back go out, borrow and receive come in', () {
    expect(DebtMove.values.where((m) => m.out), [DebtMove.lend, DebtMove.pay]);
  });

  test('open debts first (soonest due, then biggest), settled last by name', () {
    final list = sortPeople([
      person('Zed', 0),
      person('Ani', -50000),
      person('Budi', 300000),
      person('Cici', 10000, due: DateTime(2026, 12, 20)),
      person('Adi', 0),
    ]);
    expect(list.map((p) => p.name), ['Cici', 'Budi', 'Ani', 'Adi', 'Zed']);
  });

  test('due_date is written only for a person', () {
    final d = DateTime(2027, 1, 5);
    expect(WalletDetails(type: WalletType.debt, dueDate: d).toJson()['due_date'], '2027-01-05');
    expect(const WalletDetails(type: WalletType.bank).toJson().containsKey('due_date'), isFalse);
  });

  test('debt categories are found by name', () {
    Category c(String n) => Category(id: n, userId: 'u', name: n, type: CategoryType.expense, createdAt: _t, updatedAt: _t);
    expect(debtCategories([c('Utang/Piutang'), c('Makan'), c('Pinjaman'), c('Hutang')]).map((x) => x.name), [
      'Utang/Piutang',
      'Pinjaman',
      'Hutang',
    ]);
  });

  test('an open debt with a due date is reminded the day before at 09:00; settled is not', () {
    final r = billReminders(
      subs: const [],
      wallets: [person('Budi', 200000, due: DateTime(2026, 12, 20)), person('Ani', 0, due: DateTime(2026, 12, 20))],
      now: DateTime(2026, 12, 8),
      tr: (k) => k,
      money: (v) => '$v',
    );
    expect(r, hasLength(1));
    expect(r.single.at, DateTime(2026, 12, 19, 9));
    expect(r.single.title, 'debt_reminder_owed_me');
  });
}
