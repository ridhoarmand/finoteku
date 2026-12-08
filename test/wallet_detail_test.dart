import 'package:finoteku/features/wallet/screens/wallet_detail_screen.dart';
import 'package:finoteku/models/ledger_entry.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerEntry e(String wallet, DateTime d, double signed) => LedgerEntry.fromJson({
  'kind': signed >= 0 ? 'income' : 'expense',
  'entry_id': '$wallet$d$signed',
  'wallet_id': wallet,
  'user_id': 'u',
  'amount': signed.abs(),
  'signed_amount': signed,
  'date': d.toIso8601String(),
});

void main() {
  test('dailyBalances walks back from today through own entries only', () {
    final today = DateTime(2026, 12, 8);
    final b = dailyBalances(
      [
        e('a', DateTime(2026, 12, 8, 10), -20), // today: before it the balance was 120
        e('a', DateTime(2026, 12, 6), 50), // two days ago: before it 70
        e('b', DateTime(2026, 12, 7), 999), // other wallet: ignored
      ],
      'a',
      100,
      today,
      4,
    );
    expect(b, [70, 120, 120, 100]); // Dec 5, 6, 7, 8
  });
}
