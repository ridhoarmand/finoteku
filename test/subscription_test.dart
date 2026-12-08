import 'package:finoteku/features/subscription/bill_reminders.dart';
import 'package:finoteku/features/subscription/models/subscription.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

const uuid = 'a1b2c3d4-0000-0000-0000-000000000000';
Subscription sub(SubInterval i, double amount, DateTime next, {bool active = true}) =>
    Subscription(id: uuid, name: 'Netflix', amount: amount, interval: i, nextDate: next, active: active);

void main() {
  final now = DateTime(2026, 12, 8, 14);

  test('cost per month across intervals; days left by calendar day', () {
    expect(sub(SubInterval.yearly, 1200, now).perMonth, 100);
    expect(sub(SubInterval.weekly, 12, now).perMonth, 52);
    expect(sub(SubInterval.monthly, 54000, DateTime(2026, 12, 9)).daysLeft(now), 1);
    expect(sub(SubInterval.monthly, 54000, DateTime(2026, 12, 6)).daysLeft(now), -2);
  });

  test('next due day clamps to short months and skips a passed reminder', () {
    expect(nextDueDay(31, DateTime(2027, 2, 10)), DateTime(2027, 2, 28));
    expect(nextDueDay(10, now, before: 3), DateTime(2027, 1, 10)); // Dec 7 09:00 has passed
    expect(nextDueDay(12, now, before: 3), DateTime(2026, 12, 12)); // Dec 9 09:00 still ahead
  });

  test('reminders: subscription the day before, card with a bill 3 days before', () {
    final t0 = DateTime(2026);
    final card = Wallet(id: 'b1b2c3d4-x', userId: 'u', name: 'BCA CC', balance: -500, type: WalletType.credit,
        dueDay: 12, createdAt: t0, updatedAt: t0);
    final paid = Wallet(id: 'c1b2c3d4-x', userId: 'u', name: 'Paid', balance: 0, type: WalletType.credit,
        dueDay: 12, createdAt: t0, updatedAt: t0);
    final r = billReminders(
      subs: [sub(SubInterval.monthly, 54000, DateTime(2026, 12, 20)), sub(SubInterval.monthly, 1, now, active: false)],
      wallets: [card, paid],
      now: now,
      tr: (k) => '$k {name}',
      money: (v) => 'Rp $v',
    );
    expect(r.map((x) => (x.id, x.title, x.body, x.at)), [
      (0xa1b2c3d, 'sub_reminder_title Netflix', 'Rp 54000.0', DateTime(2026, 12, 19, 9)),
      (0xb1b2c3d, 'card_due_reminder_title BCA CC', 'Rp 500.0', DateTime(2026, 12, 9, 9)),
    ]);
  });
}
