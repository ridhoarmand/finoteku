import 'package:flutter/material.dart';

import '../../models/wallet.dart';
import '../../theme/ph_icons.dart';
import '../../utils/wallet_icon_helper.dart';

/// Card colours a user can pick; dark enough for white text on the card.
const walletPalette = <String>[
  '#1F5FBF', // biru
  '#173A6B', // navy
  '#0F7C74', // teal
  '#1E7D45', // hijau
  '#5B3FA6', // ungu
  '#C2571A', // oranye
  '#B3263A', // merah
  '#3A3F47', // grafit
];

// brand colours for well-known logos (idn-finlogos slugs)
const _brand = <String, String>{
  'bca': '#0060AF',
  'blu-bca': '#1597D3',
  'mandiri': '#003D79',
  'bri': '#00529C',
  'bni': '#F15A23',
  'bsi': '#00A39D',
  'btn': '#1B4D9B',
  'cimb-niaga': '#7A0026',
  'permata': '#00965E',
  'danamon': '#F39200',
  'jago': '#F5A300',
  'seabank': '#FF6600',
  'jenius': '#00A9E0',
  'ocbc': '#E2001A',
  'gopay': '#00AED6',
  'ovo': '#4C3494',
  'dana': '#118EEA',
  'shopee-pay': '#EE4D2D',
  'linkaja': '#E82529',
};

const _typeColor = {
  WalletType.cash: '#1E7D45',
  WalletType.bank: '#1F5FBF',
  WalletType.ewallet: '#5B3FA6',
  WalletType.credit: '#3A3F47',
  WalletType.debt: '#8A5A2B',
};

const walletTypeIcon = {
  WalletType.cash: PhRegular.money,
  WalletType.bank: PhRegular.bank,
  WalletType.ewallet: PhRegular.deviceMobile,
  WalletType.credit: PhRegular.creditCard,
  WalletType.debt: PhRegular.handshake,
};

/// i18n keys: wallet_type_cash, wallet_type_bank, ...
String walletTypeKey(WalletType t) => 'wallet_type_${t.name}';

final _creditName = RegExp(r'kartu kredit|credit|\bcc\b|kredivo|paylater|akulaku', caseSensitive: false);

/// Best guess of the type from the picked logo, else the name.
WalletType guessWalletType(String? icon, String name) {
  if (_creditName.hasMatch(name)) return WalletType.credit;
  if (WalletIconHelper.resolve(icon) == WalletIconHelper.cashIcon) return WalletType.cash;
  return switch (WalletIconHelper.logoFor(icon)?.category) {
    'bank-logo' => WalletType.bank,
    'e-wallet' || 'prepaid-card' => WalletType.ewallet,
    _ => WalletType.cash,
  };
}

Color parseHex(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

/// The card colour: the user's pick, else the brand of the logo, else the type's.
Color walletColor({String? color, String? icon, WalletType type = WalletType.cash}) =>
    parseHex(color ?? _brand[WalletIconHelper.logoFor(icon)?.slug] ?? _typeColor[type]!);

Color walletColorOf(Wallet w) => walletColor(color: w.color, icon: w.icon, type: w.type);

/// Card background: the colour darkened towards the bottom right, so white text stays
/// readable even on a light brand colour (GoPay cyan).
LinearGradient walletGradient(Color c) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color.lerp(c, Colors.black, 0.28)!, Color.lerp(c, Colors.black, 0.58)!],
);

/// Per month still to save to reach the target by its date (null without a date or
/// once reached). A month that has started counts, so the last month still asks.
double? targetPerMonth(Wallet w, DateTime now) {
  final target = w.targetAmount, date = w.targetDate;
  if (target == null || date == null || w.balance >= target) return null;
  final months = (date.year - now.year) * 12 + date.month - now.month + 1;
  return (target - w.balance) / (months < 1 ? 1 : months);
}
