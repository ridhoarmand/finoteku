import 'package:finoteku/features/wallet/wallet_style.dart';
import 'package:finoteku/models/wallet.dart';
import 'package:finoteku/utils/wallet_icon_helper.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026);
Wallet w(double balance, {WalletType type = WalletType.cash, bool hidden = false, double? target, DateTime? by}) =>
    Wallet(id: 'x', userId: 'u', name: 'x', balance: balance, type: type, isHidden: hidden,
        targetAmount: target, targetDate: by, createdAt: t0, updatedAt: t0);

void main() {
  test('type is guessed from the logo, else the name', () {
    expect(guessWalletType('assets/finlogos/bca.svg', 'BCA'), WalletType.bank);
    expect(guessWalletType('assets/finlogos/gopay.svg', 'GoPay'), WalletType.ewallet);
    expect(guessWalletType(WalletIconHelper.cashIcon, 'Dompet'), WalletType.cash);
    expect(guessWalletType('assets/finlogos/bca.svg', 'Kartu Kredit BCA'), WalletType.credit);
    expect(guessWalletType(null, 'Celengan'), WalletType.cash);
  });

  test('a credit card is owed money and stays out of the total', () {
    final card = w(-250000, type: WalletType.credit);
    expect((card.owed, card.inTotal), (250000.0, false));
    expect((w(-5).owed, w(-5).inTotal, w(5, hidden: true).inTotal), (0.0, true, false));
  });

  test('saving per month counts the month in progress', () {
    final now = DateTime(2026, 12, 8);
    expect(targetPerMonth(w(1000, target: 7000, by: DateTime(2027, 5, 1)), now), 1000); // Dec..May = 6
    expect(targetPerMonth(w(1000, target: 3000, by: DateTime(2026, 1, 1)), now), 2000); // past date: all now
    expect(targetPerMonth(w(9000, target: 3000, by: DateTime(2027)), now), isNull);
    expect(targetPerMonth(w(0, target: 3000), now), isNull);
  });

  test('every type has a colour', () {
    for (final t in WalletType.values) {
      expect(walletColor(type: t), isNotNull);
    }
    expect(walletColor(color: '#1F5FBF').toARGB32(), 0xFF1F5FBF);
  });
}
