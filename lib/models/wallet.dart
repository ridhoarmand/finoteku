/// What a wallet is; drives its card look and, for [credit], how its balance reads.
/// [debt] is not a wallet but a person (utang-piutang): plus = they owe me, minus = I owe
/// them; money to or from them is a transfer. Kept out of totals and wallet pickers.
enum WalletType {
  cash,
  bank,
  ewallet,
  credit,
  debt;

  static WalletType parse(String? s) => values.firstWhere((t) => t.name == s, orElse: () => cash);
}

class Wallet {
  final String id;
  final String userId;
  final String name;
  final double balance;
  final String currency;
  final String? icon; // Icon path
  final bool isHidden;
  final WalletType type;
  final String? color; // '#RRGGBB'; null = default for the type/brand
  final double? creditLimit;
  final int? statementDay;
  final int? dueDay;
  final double? targetAmount;
  final DateTime? targetDate;
  final DateTime? dueDate; // debt: when it should be paid back
  final DateTime createdAt;
  final DateTime updatedAt;

  const Wallet({
    required this.id,
    required this.userId,
    required this.name,
    required this.balance,
    this.currency = 'IDR',
    this.icon,
    this.isHidden = false,
    this.type = WalletType.cash,
    this.color,
    this.creditLimit,
    this.statementDay,
    this.dueDay,
    this.targetAmount,
    this.targetDate,
    this.dueDate,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCredit => type == WalletType.credit;
  bool get isDebt => type == WalletType.debt;

  /// Offered where money is kept or spent from (pickers, lists): not a person.
  bool get isMoney => !isDebt;

  /// Part of the "all wallets" balance: visible, not a credit card (its debt is shown apart)
  /// and not a person.
  bool get inTotal => !isHidden && !isCredit && !isDebt;

  /// What is owed on a credit card (its negative balance), 0 when nothing is.
  double get owed => isCredit && balance < 0 ? -balance : 0;

  factory Wallet.fromJson(Map<String, dynamic> json) {
    double? num_(String k) => (json[k] as num?)?.toDouble();
    return Wallet(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      balance: (json['balance'] as num).toDouble(),
      currency: json['currency'] as String? ?? 'IDR',
      icon: json['icon'] as String?,
      isHidden: json['is_hidden'] as bool? ?? false,
      type: WalletType.parse(json['type'] as String?),
      color: json['color'] as String?,
      creditLimit: num_('credit_limit'),
      statementDay: json['statement_day'] as int?,
      dueDay: json['due_day'] as int?,
      targetAmount: num_('target_amount'),
      targetDate: json['target_date'] == null ? null : DateTime.parse(json['target_date'] as String),
      dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Wallet && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'Wallet(id: $id, name: $name, balance: $balance, currency: $currency)';
  }
}

/// The card fields set in the wallet form. Written as a whole (nulls included) so a
/// limit or target can be cleared.
class WalletDetails {
  final WalletType type;
  final String? color;
  final double? creditLimit;
  final int? statementDay;
  final int? dueDay;
  final double? targetAmount;
  final DateTime? targetDate;
  final DateTime? dueDate; // debt only

  const WalletDetails({
    this.type = WalletType.cash,
    this.color,
    this.creditLimit,
    this.statementDay,
    this.dueDay,
    this.targetAmount,
    this.targetDate,
    this.dueDate,
  });

  factory WalletDetails.of(Wallet w) => WalletDetails(
    type: w.type,
    color: w.color,
    creditLimit: w.creditLimit,
    statementDay: w.statementDay,
    dueDay: w.dueDay,
    targetAmount: w.targetAmount,
    targetDate: w.targetDate,
    dueDate: w.dueDate,
  );

  static String? _day(DateTime? d) =>
      d == null ? null : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() {
    final credit = type == WalletType.credit;
    return {
      // only for a person, so saving a wallet never needs the due_date column
      if (type == WalletType.debt) 'due_date': _day(dueDate),
      'type': type.name,
      'color': color,
      // limit and dates only mean something on a credit card
      'credit_limit': credit ? creditLimit : null,
      'statement_day': credit ? statementDay : null,
      'due_day': credit ? dueDay : null,
      'target_amount': targetAmount,
      'target_date': _day(targetDate),
    };
  }
}

class CreateWalletRequest {
  final String name;
  final double initialBalance;
  final String currency;
  final String? icon;
  final WalletDetails details;

  const CreateWalletRequest({
    required this.name,
    required this.initialBalance,
    this.currency = 'IDR',
    this.icon,
    this.details = const WalletDetails(),
  });
}

class UpdateWalletRequest {
  final String? name;
  final double? balance;
  final String? currency;
  final String? icon;
  final bool? isHidden;
  final WalletDetails? details; // null = leave the card fields as they are

  const UpdateWalletRequest({
    this.name,
    this.balance,
    this.currency,
    this.icon,
    this.isHidden,
    this.details,
  });
}
