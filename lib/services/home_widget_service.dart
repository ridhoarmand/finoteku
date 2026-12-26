import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart' show AppLifecycleListener, ValueNotifier, WidgetsBinding;
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../features/notif_reader/notif_offer.dart';
import '../core/logging/logger.dart';
import '../models/category.dart';
import '../models/ledger_entry.dart';
import '../models/wallet.dart';
import '../utils/currency_formatter.dart';

/// One recent transaction on the widget.
typedef WidgetTx = ({String title, double signed, DateTime date});

/// What the home-screen widget shows.
typedef WidgetSnapshot = ({
  double balance,
  double monthIncome,
  double monthExpense,
  List<WidgetTx> recent,
  DateTime? lastEntry,
});

/// Same numbers as Beranda: balance over visible wallets, this month's income and
/// expense ([month]: entries since the 1st, transfers left out), plus the 3 newest
/// transactions in [latest] (newest first) titled by their note, else their category.
WidgetSnapshot widgetSnapshot({
  required List<LedgerEntry> month,
  required List<LedgerEntry> latest,
  required List<Wallet> wallets,
  required List<Category> categories,
}) {
  final txs = month.where((e) => e.transferId == null);
  double sum(bool income) => txs.where((e) => (e.signedAmount >= 0) == income).fold(0, (s, e) => s + e.amount);
  final catName = {for (final c in categories) c.id: c.name};
  final recent = [
    for (final e in latest.where((e) => e.transferId == null).take(3))
      (
        title: (e.notes?.trim().isNotEmpty ?? false) ? e.notes!.trim() : (catName[e.categoryId] ?? '-'),
        signed: e.signedAmount,
        date: e.date,
      ),
  ];
  final dates = [...month, ...latest].map((e) => e.date);
  return (
    balance: wallets.where((w) => w.inTotal).fold<double>(0, (s, w) => s + w.balance),
    monthIncome: sum(true),
    monthExpense: sum(false),
    recent: recent,
    lastEntry: dates.isEmpty ? null : dates.reduce((a, b) => a.isAfter(b) ? a : b),
  );
}

/// Bridge to the Android widget (android/.../FinotekuWidget.kt). No-op elsewhere.
/// The widget keeps its own show/hide-amounts switch, so real numbers are always sent.
class HomeWidgetService {
  static const _provider = 'id.ridhoarmand.finoteku.FinotekuWidget';
  static final _day = DateFormat('yyyy-MM-dd');
  static String? _lastPushed;
  static AppLifecycleListener? _lifecycle;

  static bool get _android => !kIsWeb && Platform.isAndroid;

  /// [labels]: already translated texts, keyed as the widget reads them;
  /// [locale]: the app language, for dates like "2 Des".
  static Future<void> push(WidgetSnapshot s, {required Map<String, String> labels, required String locale}) async {
    if (!_android) return;
    String money(double v) => CurrencyFormatter.format(v.abs(), 'IDR');
    final data = <String, Object>{
      'signed_in': true,
      'balance': CurrencyFormatter.format(s.balance, 'IDR'),
      'month_income': money(s.monthIncome),
      'month_expense': money(s.monthExpense),
      'last_entry_day': s.lastEntry == null ? '' : _day.format(s.lastEntry!),
      'tx_count': s.recent.length,
      for (final (i, t) in s.recent.indexed) ...{
        'tx${i}_title': t.title,
        'tx${i}_amount': '${t.signed >= 0 ? '+' : '−'}${money(t.signed)}',
        'tx${i}_income': t.signed >= 0,
        'tx${i}_day': _day.format(t.date),
        'tx${i}_date': DateFormat('d MMM', locale).format(t.date),
      },
      ...labels,
    };
    final key = jsonEncode(data);
    if (key == _lastPushed) return;
    _lastPushed = key;
    try {
      await Future.wait([
        for (final MapEntry(:key, :value) in data.entries)
          switch (value) {
            bool b => HomeWidget.saveWidgetData<bool>(key, b),
            int n => HomeWidget.saveWidgetData<int>(key, n),
            _ => HomeWidget.saveWidgetData<String>(key, value.toString()),
          },
      ]);
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (e, st) {
      _lastPushed = null;
      AppLogger.e('home widget update failed', error: e, stackTrace: st);
    }
  }

  /// After sign-out: the widget asks to sign in instead of showing old numbers.
  static Future<void> clear() async {
    if (!_android) return;
    _lastPushed = null;
    try {
      await HomeWidget.saveWidgetData<bool>('signed_in', false);
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (e, st) {
      AppLogger.e('home widget clear failed', error: e, stackTrace: st);
    }
  }

  /// A "+ Catat" tap not handled yet. Set from the first moment (see [start]), used by
  /// [listenForAdd] once the app can navigate: at a cold start the tap arrives during
  /// the splash, long before the shell exists.
  static final _wantsAdd = ValueNotifier(false);
  static NotifOffer? _offer; // what to fill in, when the tap was "Catat" on a notification offer
  static bool _addListener = false;

  /// Call once in main(), before runApp, so no "+ Catat" tap is missed: checks now
  /// (cold start) and whenever the app comes back to the front (warm).
  static void start() {
    if (!_android || _lifecycle != null) return;
    _lifecycle = AppLifecycleListener(onResume: _checkAdd);
    _checkAdd();
  }

  /// AddFromWidgetActivity.kt stores the time of a "+ Catat" tap. Only a tap from just
  /// now opens the form; an older one (the app was killed before handling it) is dropped.
  static Future<void> _checkAdd() async {
    try {
      final at = await HomeWidget.getWidgetData<int>(_addKey);
      if (at == null) return;
      await HomeWidget.saveWidgetData<int>(_addKey, null);
      final offer = await HomeWidget.getWidgetData<String>('add_offer');
      await HomeWidget.saveWidgetData<String>('add_offer', null);
      if (DateTime.now().millisecondsSinceEpoch - at >= 30000) return;
      _offer = offer == null ? null : NotifOffer.fromJson(jsonDecode(offer) as Map<String, dynamic>);
      _wantsAdd.value = true;
    } catch (e) {
      AppLogger.e('home widget add check failed', error: e);
    }
  }

  static const _addKey = 'add_requested_at';

  /// Runs [openAdd] for each pending "+ Catat" tap, now and later. Call where the app can
  /// navigate (signed in, router ready). Once per process.
  static void listenForAdd(void Function(NotifOffer?) openAdd) {
    if (!_android || _addListener) return;
    _addListener = true;
    void check() {
      if (!_wantsAdd.value) return;
      _wantsAdd.value = false;
      final offer = _offer;
      WidgetsBinding.instance.addPostFrameCallback((_) => openAdd(offer));
    }

    _wantsAdd.addListener(check);
    check();
  }
}
