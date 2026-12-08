import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../models/category.dart';
import '../../../models/wallet.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/ph_icons.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/keyboard.dart';
import '../../category/providers/category_providers.dart';
import '../../transaction/widgets/amount_section.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../models/subscription.dart';
import '../providers/subscription_providers.dart';

class SubscriptionFormScreen extends ConsumerStatefulWidget {
  final Subscription? initial;
  // prefill for a new one, e.g. a bank's monthly admin fee from the wallet's page
  final String? name;
  final String? walletId;
  const SubscriptionFormScreen({super.key, this.initial, this.name, this.walletId});

  @override
  ConsumerState<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends ConsumerState<SubscriptionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _amountFocus = FocusNode();
  SubInterval _interval = SubInterval.monthly;
  late DateTime _next;
  String? _walletId;
  String? _categoryId;
  bool _active = true;
  bool _endOfMonth = false; // monthly/yearly: always the last day, whatever the month's length
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    final now = DateTime.now();
    _next = s?.nextDate ?? DateTime(now.year, now.month + 1, now.day);
    _name.text = widget.name ?? '';
    _walletId = widget.walletId;
    if (s != null) {
      _name.text = s.name;
      _amount.text = CurrencyFormatter.formatForInput(s.amount);
      _interval = s.interval;
      _walletId = s.walletId;
      _categoryId = s.categoryId;
      _active = s.active;
      _endOfMonth = s.endOfMonth;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _pickWallet(String userId) async {
    _unfocus();
    final title = Uri.encodeComponent(ref.tr(context, 'select_wallet_title'));
    final r = await context.push('/wallets/select?userId=$userId&title=$title');
    if (r is Wallet) setState(() => _walletId = r.id);
  }

  Future<void> _pickCategory(String userId) async {
    _unfocus();
    final title = Uri.encodeComponent(ref.tr(context, 'select_category_title'));
    final r = await context.push('/categories/select?userId=$userId&title=$title');
    if (r is Category) setState(() => _categoryId = r.id);
  }

  Future<void> _pickDate() async {
    _unfocus();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _next,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) setState(() => _next = _endOfMonth ? _lastDay(d) : d);
  }

  static DateTime _lastDay(DateTime d) => DateTime(d.year, d.month + 1, 0);

  Future<void> _save(String userId) async {
    await closeKeyboard(context);
    if (!mounted || !_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final saved = ref.tr(context, 'sub_saved');
    setState(() => _saving = true);
    try {
      await ref
          .read(subscriptionServiceProvider)
          .save(
            userId,
            Subscription(
              id: widget.initial?.id ?? '',
              name: _name.text.trim(),
              amount: CurrencyFormatter.parse(_amount.text) ?? 0,
              walletId: _walletId,
              categoryId: _categoryId,
              interval: _interval,
              nextDate: _next,
              dayOfMonth: _endOfMonth ? 31 : _next.day,
              active: _active,
            ),
            id: widget.initial?.id,
          );
      HapticFeedback.lightImpact();
      ref.read(subscriptionRefreshProvider.notifier).bump();
      if (mounted) Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(saved)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(ref.tr(context, 'sub_delete_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ref.tr(context, 'cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(ref.tr(context, 'delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(subscriptionServiceProvider).delete(widget.initial!.id);
    ref.read(subscriptionRefreshProvider.notifier).bump();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userId = ref.watch(currentUserProvider).value?.id;
    if (userId == null) return const Scaffold();
    final wallet = (ref.watch(walletsProvider(userId)).value ?? const <Wallet>[])
        .where((w) => w.id == _walletId)
        .firstOrNull;
    final category = (ref.watch(categoriesAllProvider(userId)).value ?? const <Category>[])
        .where((c) => c.id == _categoryId)
        .firstOrNull;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final choose = ref.tr(context, 'sub_choose');

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.tr(context, widget.initial == null ? 'sub_add' : 'sub_edit')),
        actions: [
          if (widget.initial != null)
            IconButton(
              tooltip: ref.tr(context, 'delete'),
              icon: Icon(PhRegular.trash, color: theme.colorScheme.error),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: ref.tr(context, 'sub_name'),
                hintText: ref.tr(context, 'sub_name_hint'),
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? ref.tr(context, 'sub_name_required') : null,
            ),
            const SizedBox(height: 20),
            AmountSection(
              controller: _amount,
              focusNode: _amountFocus,
              onSubmitted: _unfocus,
              onTapOutside: _unfocus,
              labelKey: 'sub_amount',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final i in SubInterval.values)
                  ChoiceChip(
                    label: Text(ref.tr(context, 'sub_${i.name}')),
                    selected: _interval == i,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _interval = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhRegular.calendarBlank),
              title: Text(ref.tr(context, 'sub_next_date')),
              subtitle: Text(DateFormat('EEEE, d MMMM y', locale).format(_next)),
              onTap: _pickDate,
            ),
            if (_interval != SubInterval.weekly)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(PhRegular.repeat),
                title: Text(ref.tr(context, 'sub_end_of_month')),
                subtitle: Text(ref.tr(context, 'sub_end_of_month_hint')),
                value: _endOfMonth,
                onChanged: (v) => setState(() {
                  _endOfMonth = v;
                  if (v) _next = _lastDay(_next);
                }),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhRegular.wallet),
              title: Text(ref.tr(context, 'sub_wallet')),
              subtitle: Text(wallet?.name ?? choose),
              trailing: const Icon(PhRegular.caretRight, size: 16),
              onTap: () => _pickWallet(userId),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhRegular.squaresFour),
              title: Text(ref.tr(context, 'sub_category')),
              subtitle: Text(category?.name ?? choose),
              trailing: const Icon(PhRegular.caretRight, size: 16),
              onTap: () => _pickCategory(userId),
            ),
            if (widget.initial != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ref.tr(context, 'sub_active')),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            if (_walletId == null || _categoryId == null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(ref.tr(context, 'sub_needs_setup'), style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              textStyle: theme.textTheme.titleMedium,
            ),
            onPressed: _saving ? null : () => _save(userId),
            child: Text(ref.tr(context, 'save')),
          ),
        ),
      ),
    );
  }
}
