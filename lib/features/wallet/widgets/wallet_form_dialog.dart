import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:finoteku/theme/app_theme.dart';
import 'package:finoteku/theme/ph_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/wallet.dart';
import '../../../utils/wallet_icon_helper.dart';
import '../../../utils/currency_formatter.dart';
import '../../../core/localization/app_localizations.dart';
import '../../transaction/widgets/amount_section.dart';
import '../../../utils/keyboard.dart';
import '../../../utils/thousand_separator_formatter.dart';
import '../wallet_style.dart';

class WalletFormDialog extends ConsumerStatefulWidget {
  final String title;
  final UpdateWalletRequest? initialData;
  final Future<void> Function(dynamic request) onSave; // accepts CreateWalletRequest or UpdateWalletRequest

  const WalletFormDialog({super.key, required this.title, this.initialData, required this.onSave});

  @override
  ConsumerState<WalletFormDialog> createState() => _WalletFormDialogState();
}

class _WalletFormDialogState extends ConsumerState<WalletFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();
  final _balanceFocus = FocusNode();
  String? _autoName; // name last filled in from a logo
  String _selectedCurrency = 'IDR';
  String? _selectedIcon;
  bool _isHidden = false;
  bool _isLoading = false;
  WalletType _type = WalletType.cash;
  bool _typePicked = false; // until the user picks, the type follows the logo/name
  String? _color; // null = auto (brand or type colour)
  final _limitController = TextEditingController();
  final _statementController = TextEditingController();
  final _dueController = TextEditingController();
  bool _hasTarget = false;
  final _targetController = TextEditingController();
  DateTime? _targetDate;

  final List<String> _currencies = const ['IDR', 'USD', 'EUR', 'GBP', 'JPY', 'SGD', 'MYR'];

  @override
  void initState() {
    super.initState();
    final d = widget.initialData?.details;
    if (d != null) {
      _type = d.type;
      _typePicked = true;
      _color = d.color;
      _limitController.text = d.creditLimit == null ? '' : CurrencyFormatter.formatForInput(d.creditLimit!);
      _statementController.text = d.statementDay?.toString() ?? '';
      _dueController.text = d.dueDay?.toString() ?? '';
      _hasTarget = d.targetAmount != null;
      _targetController.text = d.targetAmount == null ? '' : CurrencyFormatter.formatForInput(d.targetAmount!);
      _targetDate = d.targetDate;
    }
    if (widget.initialData != null) {
      _nameController.text = widget.initialData!.name ?? '';
      if (widget.initialData!.balance != null) {
        // a credit card shows its bill: the balance with the sign flipped
        _balanceController.text = CurrencyFormatter.formatForInput(_shown(widget.initialData!.balance!));
      }
      _selectedCurrency = widget.initialData!.currency ?? 'IDR';
      _selectedIcon = widget.initialData!.icon;
      _isHidden = widget.initialData!.isHidden ?? false;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    _balanceFocus.dispose();
    _limitController.dispose();
    _statementController.dispose();
    _dueController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // Logo first: picking one also names the wallet
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.rBlock),
                onTap: _pickIcon,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: WalletIconHelper.buildIcon(_selectedIcon, size: 64, color: context.colors.muted),
                ),
              ),
            ),
            Center(
              child: TextButton.icon(
                onPressed: _pickIcon,
                icon: const Icon(PhRegular.pencilSimple, size: 16),
                label: Text(ref.tr(context, 'wallet_select_icon')),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (name) {
                if (!_typePicked) setState(() => _setType(guessWalletType(_selectedIcon, name)));
              },
              decoration: InputDecoration(labelText: ref.tr(context, 'wallet_name_label')),
              validator: (value) =>
                  (value == null || value.trim().isEmpty) ? ref.tr(context, 'wallet_name_required') : null,
            ),
            const SizedBox(height: 24),
            AmountSection(
              controller: _balanceController,
              focusNode: _balanceFocus,
              onSubmitted: _unfocus,
              onTapOutside: _unfocus,
              labelKey: _type == WalletType.credit ? 'wallet_bill' : 'wallet_balance_label',
              prefix: _selectedCurrency == 'IDR' ? 'Rp' : _selectedCurrency,
              allowZero: true,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedCurrency,
              decoration: InputDecoration(labelText: ref.tr(context, 'wallet_currency_label')),
              items: _currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (value) => setState(() => _selectedCurrency = value ?? 'IDR'),
            ),
            const SizedBox(height: 20),
            _label(theme, 'wallet_type_label'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in WalletType.values.where((t) => t != WalletType.debt))
                  ChoiceChip(
                    avatar: Icon(walletTypeIcon[t], size: 18),
                    label: Text(ref.tr(context, walletTypeKey(t))),
                    selected: _type == t,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _typePicked = true;
                      _setType(t);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _label(theme, 'wallet_color_label'),
            _colorPicker(),
            if (_type == WalletType.credit) ...[
              const SizedBox(height: 20),
              _moneyField(_limitController, 'wallet_credit_limit'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _dayField(_statementController, 'wallet_statement_day')),
                  const SizedBox(width: 12),
                  Expanded(child: _dayField(_dueController, 'wallet_due_day')),
                ],
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(PhRegular.target),
              title: Text(ref.tr(context, 'wallet_target')),
              value: _hasTarget,
              onChanged: (v) => setState(() => _hasTarget = v),
            ),
            if (_hasTarget) ...[
              _moneyField(_targetController, 'wallet_target_amount', required: true),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(PhRegular.calendarBlank),
                title: Text(ref.tr(context, 'wallet_target_date')),
                subtitle: _targetDate == null
                    ? null
                    : Text(
                        DateFormat('d MMMM y', Localizations.localeOf(context).toLanguageTag()).format(_targetDate!),
                      ),
                trailing: _targetDate == null
                    ? null
                    : IconButton(icon: const Icon(PhRegular.x), onPressed: () => setState(() => _targetDate = null)),
                onTap: _pickTargetDate,
              ),
            ],
          ],
        ),
      ),
      // Save stays reachable above the keyboard, same as the transaction form
      // (a Scaffold does not lift its bottomNavigationBar over the keyboard by itself)
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              textStyle: theme.textTheme.titleMedium,
            ),
            onPressed: _isLoading ? null : _handleSave,
            child: _isLoading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(ref.tr(context, 'save')),
          ),
        ),
      ),
    );
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  double _shown(double balance) => _type == WalletType.credit ? -balance : balance;

  /// Changing to or from credit card keeps the balance: the field flips between
  /// balance and bill.
  void _setType(WalletType t) {
    if ((t == WalletType.credit) != (_type == WalletType.credit)) {
      final v = CurrencyFormatter.parse(_balanceController.text);
      if (v != null && v != 0) _balanceController.text = CurrencyFormatter.formatForInput(-v);
    }
    _type = t;
  }

  Widget _label(ThemeData theme, String key) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(ref.tr(context, key), style: theme.textTheme.labelLarge?.copyWith(color: context.colors.muted)),
  );

  Widget _colorPicker() {
    final auto = walletColor(icon: _selectedIcon, type: _type);
    Widget dot(String? hex) {
      final c = hex == null ? auto : parseHex(hex);
      final selected = _color == hex;
      return Semantics(
        button: true,
        selected: selected,
        label: hex ?? ref.tr(context, 'wallet_color_auto'),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => setState(() => _color = hex),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: walletGradient(c),
              border: Border.all(
                color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: hex == null
                ? const Center(
                    child: Text(
                      'A',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  )
                : selected
                ? const Icon(PhRegular.check, color: Colors.white, size: 18)
                : null,
          ),
        ),
      );
    }

    return Wrap(spacing: 10, runSpacing: 10, children: [dot(null), for (final h in walletPalette) dot(h)]);
  }

  Widget _moneyField(TextEditingController c, String labelKey, {bool required = false}) => TextFormField(
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, ThousandSeparatorFormatter()],
    decoration: InputDecoration(labelText: ref.tr(context, labelKey), prefixText: 'Rp '),
    validator: (v) =>
        required && (CurrencyFormatter.parse(v ?? '') ?? 0) <= 0 ? ref.tr(context, 'amount_validation_invalid') : null,
  );

  Widget _dayField(TextEditingController c, String labelKey) => TextFormField(
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
    decoration: InputDecoration(labelText: ref.tr(context, labelKey)),
    validator: (v) {
      if (v == null || v.isEmpty) return null;
      final d = int.tryParse(v);
      return d == null || d < 1 || d > 31 ? ref.tr(context, 'wallet_day_invalid') : null;
    },
  );

  Future<void> _pickTargetDate() async {
    _unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? DateTime(now.year + 1, now.month, now.day),
      firstDate: now,
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  WalletDetails get _details {
    int? day(TextEditingController c) => int.tryParse(c.text);
    final limit = CurrencyFormatter.parse(_limitController.text);
    return WalletDetails(
      type: _type,
      color: _color,
      creditLimit: limit != null && limit > 0 ? limit : null,
      statementDay: day(_statementController),
      dueDay: day(_dueController),
      targetAmount: _hasTarget ? CurrencyFormatter.parse(_targetController.text) : null,
      targetDate: _hasTarget ? _targetDate : null,
    );
  }

  /// Logo sheet (search + bank / e-wallet chips). '' = back to the default icon.
  Future<void> _pickIcon() async {
    _unfocus();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.viewInsetsOf(sheet).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ref.tr(context, 'wallet_select_icon_title'),
                        style: Theme.of(sheet).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(sheet, ''),
                      child: Text(ref.tr(context, 'wallet_use_default')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: WalletIconHelper.buildIconSelectionGrid(
                    selectedIcon: _selectedIcon,
                    onIconSelected: (path) => Navigator.pop(sheet, path),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedIcon = picked.isEmpty ? null : picked;
      // the name follows the logo until the user types one of their own
      final name = _nameController.text.trim();
      final logoName = picked == WalletIconHelper.cashIcon ? 'Tunai' : WalletIconHelper.logoFor(picked)?.name;
      if (logoName != null && (name.isEmpty || name == _autoName)) {
        _nameController.text = _autoName = logoName;
      }
      if (!_typePicked) _setType(guessWalletType(_selectedIcon, _nameController.text));
    });
  }

  Future<void> _handleSave() async {
    await closeKeyboard(context);
    if (!mounted || !_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final balance = _shown(CurrencyFormatter.parse(_balanceController.text) ?? 0);
      if (widget.initialData != null) {
        final request = UpdateWalletRequest(
          name: _nameController.text.trim(),
          // Only on a real edit: the shown value may be stale, and writing it back
          // would erase transactions recorded meanwhile (e.g. by the bot).
          balance: balance != widget.initialData!.balance ? balance : null,
          currency: _selectedCurrency,
          icon: _selectedIcon,
          isHidden: _isHidden,
          details: _details,
        );
        await widget.onSave(request);
      } else {
        final request = CreateWalletRequest(
          name: _nameController.text.trim(),
          initialBalance: balance,
          currency: _selectedCurrency,
          icon: _selectedIcon,
          details: _details,
        );
        await widget.onSave(request);
      }
      HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.initialData != null
                  ? ref.tr(context, 'wallet_updated_success')
                  : ref.tr(context, 'wallet_created_success'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${ref.tr(context, 'error_saving')}: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
