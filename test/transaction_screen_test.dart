import 'package:finoteku/features/category/providers/category_providers.dart';
import 'package:finoteku/features/transaction/providers/transaction_filter.dart';
import 'package:finoteku/features/transaction/providers/transaction_providers.dart';
import 'package:finoteku/features/transaction/screens/transaction_screen.dart';
import 'package:finoteku/features/wallet/providers/wallet_providers.dart';
import 'package:finoteku/models/category.dart';
import 'package:finoteku/models/ledger_entry.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:finoteku/services/supabase_service.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

final _t = DateTime(2026);

LedgerEntry _tx(String id, String notes) => LedgerEntry(
  entryId: id, userId: 'u', walletId: 'cash', categoryId: 'makan', amount: 5000, signedAmount: -5000,
  date: DateUtils.dateOnly(DateTime.now()), notes: notes, kind: 'transaction',
);

void main() {
  late ProviderContainer container;
  late List<LedgerEntry> entries;

  // the tab bar disposes the screen: showing another widget and coming back does the same
  Future<void> show(WidgetTester t, Widget screen) async {
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light(), home: screen),
      ),
    );
    await t.pumpAndSettle();
  }

  setUp(() {
    entries = [_tx('1', 'Kopi susu'), _tx('2', 'Parkir')];
    SharedPreferences.setMockInitialValues({});
    container = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWith(
          (_) => Stream.value(
            const User(id: 'u', appMetadata: {}, userMetadata: {}, aud: '', createdAt: '2026-01-01T00:00:00Z'),
          ),
        ),
        ledgerEntriesProvider.overrideWith((ref, _) async {
          ref.watch(transactionRefreshTriggerProvider);
          return [...entries];
        }),
        walletsProvider('u').overrideWith(
          (_) async => [Wallet(id: 'cash', userId: 'u', name: 'Tunai', balance: 0, createdAt: _t, updatedAt: _t)],
        ),
        categoriesAllProvider('u').overrideWith(
          (_) async => [
            Category(id: 'makan', userId: 'u', name: 'Makanan', type: CategoryType.expense, createdAt: _t, updatedAt: _t),
          ],
        ),
      ],
    );
  });
  tearDown(() => container.dispose());

  testWidgets('a search still filtering after a tab switch is still shown', (t) async {
    await show(t, const TransactionScreen());
    await t.tap(find.byTooltip('Search transactions...'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'kopi');
    await t.pumpAndSettle();
    expect(find.text('Parkir'), findsNothing);

    await show(t, const SizedBox());
    await show(t, const TransactionScreen());
    expect(find.text('Parkir'), findsNothing);
    expect(find.widgetWithText(TextField, 'kopi'), findsOneWidget);
  });

  testWidgets('reset on the empty list also clears the search box', (t) async {
    await show(t, const TransactionScreen());
    await t.tap(find.byTooltip('Search transactions...'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, 'Reset'));
    await t.pumpAndSettle();
    expect(find.text('Parkir'), findsOneWidget);
    expect(find.text('zzz'), findsNothing);
  });

  testWidgets('active filters come first, and a filter on a deleted wallet still shows', (t) async {
    t.view.physicalSize = const Size(480, 800);
    t.view.devicePixelRatio = 1; // the test font is about twice as wide as the real one
    addTearDown(t.view.reset);
    container.read(transactionFilterProvider.notifier).update((_) => const TxFilter(categoryId: 'makan', walletId: 'gone'));
    await show(t, const TransactionScreen());
    expect(find.byTooltip('Clear wallet filter').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Clear category filter').hitTestable(), findsOneWidget);
  });

  testWidgets('the refresh button loads what was recorded elsewhere', (t) async {
    await show(t, const TransactionScreen());
    entries.add(_tx('3', 'Batagor'));
    expect(find.text('Batagor'), findsNothing);
    await t.tap(find.byTooltip('Refresh'));
    await t.pumpAndSettle();
    expect(find.text('Batagor'), findsOneWidget);
  });
}
