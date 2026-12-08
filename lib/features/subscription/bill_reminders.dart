import '../../models/wallet.dart';
import 'models/subscription.dart';

typedef BillReminder = ({int id, String title, String body, DateTime at});

/// Stable notification id from a row's uuid (first 28 bits).
int reminderId(String uuid) => int.parse(uuid.replaceAll('-', '').substring(0, 7), radix: 16);

/// The next date with day [day] (clamped to the month's length) whose reminder,
/// [before] days earlier at 09:00, is still ahead of [now].
DateTime nextDueDay(int day, DateTime now, {int before = 0}) {
  for (var m = 0; ; m++) {
    final last = DateTime(now.year, now.month + m + 1, 0).day;
    final due = DateTime(now.year, now.month + m, day > last ? last : day);
    if (due.subtract(Duration(days: before)).add(const Duration(hours: 9)).isAfter(now)) return due;
  }
}

/// Reminders at 09:00: a subscription the day before it is due, a credit card with
/// a bill 3 days before its due day, an unsettled debt (either way) the day before its
/// due date. Past times are left for the scheduler to drop.
List<BillReminder> billReminders({
  required List<Subscription> subs,
  required List<Wallet> wallets,
  required DateTime now,
  required String Function(String key) tr,
  required String Function(double amount) money,
}) {
  DateTime at9(DateTime d) => DateTime(d.year, d.month, d.day, 9);
  return [
    for (final s in subs)
      if (s.active)
        (
          id: reminderId(s.id),
          title: tr('sub_reminder_title').replaceAll('{name}', s.name),
          body: money(s.amount),
          at: at9(s.nextDate.subtract(const Duration(days: 1))),
        ),
    for (final w in wallets)
      if (!w.isHidden && w.owed > 0 && w.dueDay != null)
        (
          id: reminderId(w.id),
          title: tr('card_due_reminder_title').replaceAll('{name}', w.name),
          body: money(w.owed),
          at: at9(nextDueDay(w.dueDay!, now, before: 3).subtract(const Duration(days: 3))),
        ),
    for (final w in wallets)
      if (w.isDebt && w.balance != 0 && w.dueDate != null)
        (
          id: reminderId(w.id),
          title: tr(w.balance > 0 ? 'debt_reminder_owed_me' : 'debt_reminder_i_owe').replaceAll('{name}', w.name),
          body: money(w.balance.abs()),
          at: at9(w.dueDate!.subtract(const Duration(days: 1))),
        ),
  ];
}
