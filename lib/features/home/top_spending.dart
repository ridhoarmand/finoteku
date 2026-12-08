import '../../models/category.dart';
import '../../models/ledger_entry.dart';

typedef SpendShare = ({String name, double amount, double share});

/// This month's biggest expense categories (sub-categories counted in their parent),
/// largest first, each with its share of all expenses. Transfers are left out.
List<SpendShare> topSpending(List<LedgerEntry> month, List<Category> categories, {int n = 3}) {
  final byId = {for (final c in categories) c.id: c};
  final sums = <String, double>{};
  for (final e in month) {
    if (e.transferId != null || e.signedAmount >= 0) continue;
    final c = byId[e.categoryId];
    final top = byId[c?.parentId] ?? c;
    final name = top?.name ?? '-';
    sums[name] = (sums[name] ?? 0) + e.amount;
  }
  final total = sums.values.fold<double>(0, (s, v) => s + v);
  final sorted = sums.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in sorted.take(n)) (name: e.key, amount: e.value, share: e.value / total)];
}
