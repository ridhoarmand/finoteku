import 'package:finoteku/features/debt/debt_service.dart';
import 'package:finoteku/features/debt/screens/debt_form_screen.dart';
import 'package:finoteku/features/subscription/bill_reminders.dart';
import 'package:finoteku/features/wallet/providers/wallet_providers.dart';
import 'package:finoteku/models/category.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:finoteku/services/supabase_service.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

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

  testWidgets('form: only money out or in, and it says who owes whom afterwards', (t) async {
    SharedPreferences.setMockInitialValues({});
    final budi = person('Budi', 100000);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWith(
            (_) => Stream.value(
              const User(id: 'u', appMetadata: {}, userMetadata: {}, aud: '', createdAt: '2026-01-01T00:00:00Z'),
            ),
          ),
          walletsProvider('u').overrideWith((_) async => [budi]),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const DebtFormScreen(out: false)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);

    Future<void> amount(String v) async {
      await t.enterText(find.byType(EditableText).at(1), v);
      await t.pumpAndSettle();
    }

    Finder after(String state) => find.textContaining('After this: $state');
    await amount('30000');
    expect(after('You owe'), findsOneWidget); // someone new: money in is a debt of mine
    await t.enterText(find.byType(EditableText).first, 'budi'); // an existing person, whatever the case
    await t.pumpAndSettle();
    expect(find.textContaining('70.000'), findsOneWidget);
    expect(after('Owes you'), findsOneWidget);
    await amount('100000');
    expect(after('Settled'), findsOneWidget);
    await amount('150000'); // paid too much
    expect(after('You owe'), findsOneWidget);
    await t.tap(find.text('Money out'));
    await t.pumpAndSettle();
    expect(find.textContaining('250.000'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
