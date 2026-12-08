import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure.dart';
import '../../core/logging/logger.dart';
import '../../models/category.dart';
import '../../models/wallet.dart';
import '../../services/supabase_service.dart';
import '../category/providers/category_providers.dart';
import '../transaction/providers/transaction_providers.dart';
import '../wallet/providers/wallet_providers.dart';

/// What happens with the money, seen from my side.
enum DebtMove {
  lend, // I lend: money leaves my wallet, they owe me more
  borrow, // I borrow: money comes in, I owe more
  receive, // they pay me back
  pay; // I pay back

  bool get out => this == lend || this == pay;
}

/// A transaction from before this feature, in a category named like a debt
/// ("Utang/Piutang", "Pinjaman"): it can be moved to a person.
class OldDebtTx {
  final String id;
  final String walletId;
  final double amount;
  final DateTime date;
  final String? notes;
  final bool expense; // expense = money went out (I lent or paid back)
  const OldDebtTx(this.id, this.walletId, this.amount, this.date, this.notes, this.expense);
}

final _debtCategory = RegExp(r'utang|hutang|piutang|pinjam', caseSensitive: false);

/// Categories that look like the old way of recording debts.
List<Category> debtCategories(List<Category> all) => all.where((c) => _debtCategory.hasMatch(c.name)).toList();

/// People, those still open first (soonest due, then biggest), settled last by name.
List<Wallet> sortPeople(Iterable<Wallet> people) {
  final list = people.toList();
  list.sort((a, b) {
    final open = (a.balance == 0 ? 1 : 0).compareTo(b.balance == 0 ? 1 : 0);
    if (open != 0) return open;
    if (a.balance != 0) {
      final ad = a.dueDate, bd = b.dueDate;
      if (ad != bd) {
        if (ad == null) return 1;
        if (bd == null) return -1;
        return ad.compareTo(bd);
      }
      final big = b.balance.abs().compareTo(a.balance.abs());
      if (big != 0) return big;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return list;
}

class DebtService {
  final SupabaseClient _db;
  DebtService(this._db);

  /// Money between my [walletId] and [personId]; [fromTransaction] is an old
  /// transaction it replaces (deleted in the same database transaction).
  Future<void> record({
    required String personId,
    required String walletId,
    required double amount,
    required DebtMove move,
    required DateTime date,
    String? notes,
    String? fromTransaction,
  }) => _run(
    'record',
    () => _db.rpc(
      'record_debt',
      params: {
        'p_person': personId,
        'p_wallet': walletId,
        'p_amount': amount,
        'p_out': move.out,
        'p_date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'p_notes': notes,
        'p_from_transaction': fromTransaction,
      },
    ),
  );

  Future<List<OldDebtTx>> oldTransactions(String userId, List<Category> categories) => _run('old', () async {
    if (categories.isEmpty) return <OldDebtTx>[];
    final types = {for (final c in categories) c.id: c.type};
    final rows = await _db
        .from('transactions')
        .select('id, wallet_id, category_id, amount, date, notes')
        .eq('user_id', userId)
        .inFilter('category_id', types.keys.toList())
        .order('date', ascending: false)
        .order('id')
        .limit(200);
    return [
      for (final r in rows)
        OldDebtTx(
          r['id'] as String,
          r['wallet_id'] as String,
          (r['amount'] as num).toDouble(),
          DateTime.parse(r['date'] as String),
          r['notes'] as String?,
          types[r['category_id']] == CategoryType.expense,
        ),
    ];
  });

  Future<T> _run<T>(String what, Future<T> Function() f) async {
    try {
      return await f();
    } catch (e, st) {
      AppLogger.e('debt $what failed', error: e, stackTrace: st);
      throw mapException(e, st);
    }
  }
}

final debtServiceProvider = Provider((ref) => DebtService(ref.watch(supabaseProvider)));

final oldDebtTransactionsProvider = FutureProvider.family<List<OldDebtTx>, String>((ref, userId) async {
  ref.watch(transactionRefreshTriggerProvider);
  final categories = debtCategories(await ref.watch(categoriesAllProvider(userId).future));
  return ref.watch(debtServiceProvider).oldTransactions(userId, categories);
});

/// After money moved: balances, lists and the old-transactions list all reload.
void refreshAfterDebt(WidgetRef ref) {
  refreshWalletProviders(ref);
  refreshTransactionProviders(ref);
}
