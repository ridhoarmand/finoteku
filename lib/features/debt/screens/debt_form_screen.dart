import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../models/wallet.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/ph_icons.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/keyboard.dart';
import '../../transaction/widgets/amount_section.dart';
import '../../wallet/providers/wallet_providers.dart';
import '../../wallet/widgets/wallet_card.dart' show debtStateKey;
import '../debt_service.dart';

/// Money to or from a person (new or existing). With [old], moves an old
/// "Utang/Piutang" transaction to a person: amount, wallet and date come from it.
class DebtFormScreen extends ConsumerStatefulWidget {
  final bool out;
  final Wallet? person;
  final OldDebtTx? old;

  /// Set when this is a tab of "Tambah transaksi": the tabs, and what was filled in there.
  /// The two controllers stay the caller's.
  final ({Widget tabs, TextEditingController amount, TextEditingController notes, Wallet? wallet, DateTime date})? inAdd;
  const DebtFormScreen({super.key, required this.out, this.person, this.old, this.inAdd});

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _formKey = GlobalKey<FormState>();
  TextEditingController? _nameField; // Autocomplete's own field
  late final _amount = widget.inAdd?.amount ?? TextEditingController();
  final _amountFocus = FocusNode();
  late final _notes = widget.inAdd?.notes ?? TextEditingController();
  late bool _out = widget.out;
  late DateTime _date;
  DateTime? _due;
  String? _walletId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final o = widget.old;
    final p = widget.person;
    _date = o?.date ?? widget.inAdd?.date ?? DateTime.now();
    _walletId = o?.walletId ?? widget.inAdd?.wallet?.id;
    _due = p?.dueDate;
    if (o != null) {
      _amount.text = CurrencyFormatter.formatForInput(o.amount);
      _notes.text = o.notes ?? '';
    }
  }

  @override
  void dispose() {
    if (widget.inAdd == null) {
      _amount.dispose();
      _notes.dispose();
    }
    _amountFocus.dispose();
    super.dispose();
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  Wallet? _person(List<Wallet> people) {
    final name = _nameField?.text.trim().toLowerCase() ?? '';
    return widget.person ?? people.where((p) => p.name.toLowerCase() == name).firstOrNull;
  }

  Future<void> _pickWallet(String userId) async {
    _unfocus();
    final title = Uri.encodeComponent(ref.tr(context, 'select_wallet_title'));
    final r = await context.push('/wallets/select?userId=$userId&title=$title');
    if (r is Wallet) setState(() => _walletId = r.id);
  }

  Future<DateTime?> _pickDay(DateTime initial) {
    _unfocus();
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
  }

  Future<void> _save(String userId, List<Wallet> people) async {
    await closeKeyboard(context);
    if (!mounted || !_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    String tr(String k) => ref.tr(context, k);
    if (_walletId == null) {
      messenger.showSnackBar(SnackBar(content: Text(tr('debt_pick_wallet'))));
      return;
    }
    final saved = tr('debt_saved');
    setState(() => _saving = true);
    try {
      final wallets = ref.read(walletRepositoryProvider);
      var person = _person(people);
      final details = WalletDetails(type: WalletType.debt, dueDate: _due);
      if (person == null) {
        person = await wallets.createWallet(
          userId,
          CreateWalletRequest(name: _nameField!.text.trim(), initialBalance: 0, details: details),
        );
      } else if (_due != widget.person?.dueDate) {
        // only when changed here: a typed name may match someone who already has a due date
        await wallets.updateWallet(person.id, userId, UpdateWalletRequest(details: details));
      }
      await ref
          .read(debtServiceProvider)
          .record(
            personId: person.id,
            walletId: _walletId!,
            amount: CurrencyFormatter.parse(_amount.text) ?? 0,
            out: _out,
            date: _date,
            notes: _notes.text.trim(),
            fromTransaction: widget.old?.id,
          );
      HapticFeedback.lightImpact();
      refreshAfterDebt(ref);
      if (mounted) Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(saved)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userId = ref.watch(currentUserProvider).value?.id;
    if (userId == null) return const Scaffold();
    String tr(String k) => ref.tr(context, k);
    final all = ref.watch(walletsProvider(userId)).value ?? const <Wallet>[];
    final people = all.where((w) => w.isDebt).toList();
    final wallet = all.where((w) => w.id == _walletId).firstOrNull;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final day = DateFormat('EEEE, d MMMM y', locale);
    final before = _person(people)?.balance ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(
          tr(widget.inAdd != null ? 'add_transaction_title' : widget.old == null ? 'debt_title' : 'debt_move_old'),
        )),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (widget.inAdd case final add?) ...[add.tabs, const SizedBox(height: 12)],
            // moving an old transaction keeps its direction
            if (widget.old == null) ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: true, label: Text(tr('debt_out')), icon: const Icon(PhRegular.arrowUpRight)),
                  ButtonSegment(value: false, label: Text(tr('debt_in')), icon: const Icon(PhRegular.arrowDownLeft)),
                ],
                selected: {_out},
                onSelectionChanged: (s) => setState(() => _out = s.first),
              ),
              const SizedBox(height: 16),
            ],
            if (widget.person != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(PhRegular.user),
                title: Text(widget.person!.name),
              )
            else
              Autocomplete<String>(
                onSelected: (_) => setState(() {}),
                optionsBuilder: (v) => people
                    .map((p) => p.name)
                    .where((n) => v.text.isNotEmpty && n.toLowerCase().contains(v.text.toLowerCase())),
                fieldViewBuilder: (context, controller, focus, onSubmit) {
                  _nameField = controller;
                  return TextFormField(
                    controller: controller,
                    focusNode: focus,
                    onChanged: (_) => setState(() {}), // the line under the amount follows the person
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: tr('debt_person'), hintText: tr('debt_person_hint')),
                    validator: (v) => (v ?? '').trim().isEmpty ? tr('debt_person_required') : null,
                  );
                },
              ),
            const SizedBox(height: 20),
            AmountSection(controller: _amount, focusNode: _amountFocus, onSubmitted: _unfocus, onTapOutside: _unfocus),
            ListenableBuilder(
              listenable: _amount,
              builder: (_, _) {
                final amount = CurrencyFormatter.parse(_amount.text) ?? 0;
                if (amount <= 0) return const SizedBox(height: 8);
                final after = before + (_out ? amount : -amount);
                final state = tr(debtStateKey(after));
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tr('debt_after').replaceAll(
                      '{state}',
                      after == 0 ? state : '$state ${CurrencyFormatter.format(after.abs(), 'IDR')}',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: context.colors.muted),
                  ),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhRegular.wallet),
              title: Text(tr(_out ? 'debt_from_wallet' : 'debt_to_wallet')),
              subtitle: Text(wallet?.name ?? tr('sub_choose')),
              trailing: widget.old == null ? const Icon(PhRegular.caretRight, size: 16) : null,
              onTap: widget.old == null ? () => _pickWallet(userId) : null,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhRegular.calendarBlank),
              title: Text(tr('debt_date')),
              subtitle: Text(day.format(_date)),
              onTap: widget.old != null
                  ? null
                  : () async {
                      final d = await _pickDay(_date);
                      if (d != null) setState(() => _date = d);
                    },
            ),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(PhRegular.bell),
                title: Text(tr('debt_due')),
                subtitle: Text(_due == null ? tr('debt_due_none') : day.format(_due!)),
                trailing: _due == null
                    ? null
                    : IconButton(
                        tooltip: tr('debt_due_clear'),
                        icon: const Icon(PhRegular.x, size: 18),
                        onPressed: () => setState(() => _due = null),
                      ),
                onTap: () async {
                  final d = await _pickDay(_due ?? _date.add(const Duration(days: 30)));
                  if (d != null) setState(() => _due = d);
                },
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              decoration: InputDecoration(labelText: tr('notes')),
              onTapOutside: (_) => _unfocus(),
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
            onPressed: _saving ? null : () => _save(userId, people),
            child: Text(tr('save')),
          ),
        ),
      ),
    );
  }
}
