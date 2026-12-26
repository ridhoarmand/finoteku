import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../../core/localization/app_localizations.dart';
import '../../models/app_update_model.dart';
import '../../services/app_update_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/ph_icons.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/wallet_icon_helper.dart';
import '../../utils/finlogos.g.dart';
import 'notif_offer.dart';

/// "Catat dari notifikasi" (Android). The normal APK explains it and offers the
/// "+ notif" APK; that one has the switches, permissions and today's history.
class NotifReaderScreen extends ConsumerStatefulWidget {
  const NotifReaderScreen({super.key});

  @override
  ConsumerState<NotifReaderScreen> createState() => _NotifReaderScreenState();
}

typedef _State = ({
  bool on,
  bool window,
  Set<String> off,
  bool listener,
  bool overlay,
  List<({String slug, String name})> apps,
  List<NotifOffer> log,
});

class _NotifReaderScreenState extends ConsumerState<NotifReaderScreen> {
  static const _native = MethodChannel('finoteku/notif_reader');
  AppLifecycleListener? _lifecycle;
  _State? _s;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!hasNotifReader) return;
    // permissions are changed in the phone's settings: look again on return
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final status = (await _native.invokeMapMethod<String, bool>('status'))!;
    final apps = (await _native.invokeListMethod<Map>('apps'))!;
    final log = jsonDecode((await _native.invokeMethod<String>('log'))!) as List;
    final off = await HomeWidget.getWidgetData<String>('notif_off_apps') ?? '';
    final s = (
      on: await HomeWidget.getWidgetData<bool>('notif_on') ?? false,
      window: await HomeWidget.getWidgetData<bool>('notif_window') ?? false,
      off: off.split(',').where((e) => e.isNotEmpty).toSet(),
      listener: status['listener']!,
      overlay: status['overlay']!,
      apps: [for (final a in apps) (slug: a['slug'] as String, name: a['name'] as String)],
      log: [for (final o in log.reversed) NotifOffer.fromJson(o as Map<String, dynamic>)],
    );
    if (mounted) setState(() => _s = s);
  }

  Future<void> _set<T>(String key, T value) async {
    await HomeWidget.saveWidgetData<T>(key, value);
    await _load();
  }

  Future<void> _call(String method) async {
    await _native.invokeMethod<void>(method);
    await _load();
  }

  Future<void> _getApk({required bool notif}) async {
    setState(() => _busy = true);
    final service = ref.read(appUpdateServiceProvider);
    final url = await service.apkUrl(notif: notif);
    final ok = url != null && await service.downloadAndInstallUpdate(url);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ref.tr(context, 'nr_unavailable'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k) => ref.tr(context, k);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: context.colors.muted);
    final s = _s;

    Widget heading(String k, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(t(k), style: theme.textTheme.titleMedium)),
          ?trailing,
        ],
      ),
    );
    Widget card(List<Widget> children) => Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

    return Scaffold(
      appBar: AppBar(title: Text(t('nr_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(t('nr_about')),
          const SizedBox(height: 8),
          Text(t('nr_privacy'), style: muted),
          const SizedBox(height: 16),
          if (!hasNotifReader) ...[
            Text(t('nr_other_apk')),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : () => _getApk(notif: true),
              icon: const Icon(PhRegular.downloadSimple, size: 18),
              label: Text(t('nr_install')),
            ),
          ] else if (s == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            card([
              SwitchListTile(
                title: Text(t('nr_on')),
                value: s.on,
                onChanged: (v) async {
                  await _set('notif_on', v);
                  if (v && !s.listener) await _call('openListener');
                },
              ),
              ListTile(
                leading: Icon(
                  s.listener ? PhRegular.shieldCheck : PhRegular.warningCircle,
                  color: s.listener ? context.colors.income : theme.colorScheme.error,
                ),
                title: Text(t('nr_access')),
                subtitle: Text(t(s.listener ? 'nr_access_ok' : 'nr_access_off')),
                trailing: const Icon(PhRegular.caretRight, size: 16),
                onTap: () => _call('openListener'),
              ),
              if (!s.listener)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('nr_restricted'), style: muted),
                      TextButton(onPressed: () => _call('openAppInfo'), child: Text(t('nr_app_info'))),
                    ],
                  ),
                ),
            ]),
            heading('nr_style'),
            card([
              RadioGroup<bool>(
                groupValue: s.window,
                onChanged: (v) => _set('notif_window', v ?? false),
                child: Column(
                  children: [
                    for (final (window, key) in [(false, 'nr_style_heads'), (true, 'nr_style_window')])
                      RadioListTile<bool>(value: window, title: Text(t(key)), subtitle: Text(t('${key}_sub'))),
                  ],
                ),
              ),
              if (s.window && !s.overlay)
                ListTile(
                  subtitle: Text(t('nr_overlay_off')),
                  trailing: TextButton(onPressed: () => _call('openOverlay'), child: Text(t('nr_allow'))),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: TextButton(onPressed: () => _call('sample'), child: Text(t('nr_sample'))),
                ),
              ),
            ]),
            heading('nr_apps'),
            card([
              for (final a in s.apps)
                SwitchListTile(
                  secondary: WalletIconHelper.buildIcon(
                    finLogos.where((l) => l.slug == a.slug).firstOrNull?.asset,
                    size: 28,
                  ),
                  title: Text(a.name),
                  value: !s.off.contains(a.slug),
                  onChanged: (v) => _set('notif_off_apps', (v ? s.off.difference({a.slug}) : {...s.off, a.slug}).join(',')),
                ),
            ]),
            heading(
              'nr_history',
              trailing: s.log.isEmpty
                  ? null
                  : TextButton(onPressed: () => _call('clearLog'), child: Text(t('nr_clear'))),
            ),
            if (s.log.isEmpty)
              Text(t('nr_history_empty'), style: muted)
            else
              card([for (final o in s.log) _HistoryTile(o)]),
            const SizedBox(height: 24),
            TextButton(
              onPressed: _busy ? null : () => _getApk(notif: false),
              child: Text(t('nr_go_back')),
            ),
          ],
        ],
      ),
    );
  }
}

/// One notification read today; tap to record it, also when it was not offered.
class _HistoryTile extends ConsumerWidget {
  final NotifOffer o;
  const _HistoryTile(this.o);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final way = switch (o.out) {
      _ when o.isTransfer => '→ ${o.toName}: ',
      true => ': ${ref.tr(context, 'nr_out')} ',
      false => ': ${ref.tr(context, 'nr_in')} ',
      null => ': ',
    };
    return ListTile(
      title: Text('${o.name}${o.isTransfer ? ' ' : ''}$way${CurrencyFormatter.format(o.amount.toDouble(), 'IDR')}'),
      subtitle: Text(
        [DateFormat('HH:mm').format(o.time), ?o.merchant, ref.tr(context, 'nr_state_${o.state}')].join(' · '),
      ),
      trailing: IconButton(
        tooltip: ref.tr(context, 'nr_copy'),
        icon: const Icon(PhRegular.copy, size: 20),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: '[${o.name}]\n${o.text}'));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ref.tr(context, 'nr_copied'))));
        },
      ),
      onTap: () => context.push('/transaction/add', extra: o),
    );
  }
}
