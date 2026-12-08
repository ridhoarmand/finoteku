enum SubInterval {
  weekly,
  monthly,
  yearly;

  static SubInterval parse(String? s) => values.firstWhere((v) => v.name == s, orElse: () => monthly);
}

class Subscription {
  final String id;
  final String name;
  final double amount;
  final String? walletId;
  final String? categoryId;
  final SubInterval interval;
  final DateTime nextDate;
  final int? dayOfMonth; // monthly/yearly: the day it falls on, cut to the month's length; 31 = end of month
  final bool active;

  const Subscription({
    required this.id,
    required this.name,
    required this.amount,
    this.walletId,
    this.categoryId,
    this.interval = SubInterval.monthly,
    required this.nextDate,
    this.dayOfMonth,
    this.active = true,
  });

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
    id: j['id'] as String,
    name: j['name'] as String,
    amount: (j['amount'] as num).toDouble(),
    walletId: j['wallet_id'] as String?,
    categoryId: j['category_id'] as String?,
    interval: SubInterval.parse(j['interval'] as String?),
    nextDate: DateTime.parse(j['next_date'] as String),
    dayOfMonth: j['day_of_month'] as int?,
    active: j['active'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'wallet_id': walletId,
    'category_id': categoryId,
    'interval': interval.name,
    'next_date':
        '${nextDate.year}-${nextDate.month.toString().padLeft(2, '0')}-${nextDate.day.toString().padLeft(2, '0')}',
    'day_of_month': interval == SubInterval.weekly ? null : dayOfMonth ?? nextDate.day,
    'active': active,
  };

  bool get endOfMonth => dayOfMonth == 31;

  /// What it costs per month, to add subscriptions of different intervals up.
  double get perMonth => switch (interval) {
    SubInterval.weekly => amount * 52 / 12,
    SubInterval.monthly => amount,
    SubInterval.yearly => amount / 12,
  };

  /// Days until it is due (0 = today, negative = overdue).
  int daysLeft(DateTime now) =>
      DateTime(nextDate.year, nextDate.month, nextDate.day).difference(DateTime(now.year, now.month, now.day)).inDays;

  /// Can be recorded in one tap (a wallet and a category are still set).
  bool get recordable => walletId != null && categoryId != null;
}
