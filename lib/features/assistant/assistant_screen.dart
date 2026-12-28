import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/localization/app_localizations.dart';
import '../../models/agent_training_model.dart';
import '../../services/agent_training_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/ph_icons.dart';
import '../../widgets/inline_error.dart';
import '../account/widgets/settings_section_widget.dart';
import 'connected_apps.dart';

/// Which assistants are connected over MCP, how to connect one, and the user's own rules.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> with WidgetsBindingObserver {
  final _rule = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rule.dispose();
    super.dispose();
  }

  // back from Muse or Claude: show what was just connected
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(connectedAppsProvider);
  }

  String _tr(String k) => ref.tr(context, k);

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs [action], then [done]; one at a time, and a failure is always shown.
  Future<void> _run(Future<void> Function() action, VoidCallback done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) done();
    } catch (_) {
      if (mounted) _say(_tr('ai_failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect(ConnectedApp app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(_tr('ai_disconnect_title').replaceAll('{name}', app.name)),
        content: Text(_tr('ai_disconnect_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(_tr('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(_tr('ai_disconnect')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => ref.read(connectedAppsServiceProvider).disconnect(app.clientId), () {
      ref.invalidate(connectedAppsProvider);
      _say(_tr('ai_disconnected').replaceAll('{name}', app.name));
    });
  }

  Future<void> _addRule() async {
    final text = _rule.text.trim();
    if (text.isEmpty) return;
    await _run(() => ref.read(agentTrainingServiceProvider).addSystemInstruction(text), () {
      _rule.clear();
      ref.invalidate(agentTrainingListProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tr('ai_title'))),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(connectedAppsProvider);
          ref.invalidate(agentTrainingListProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [_connected(), const SizedBox(height: 12), _howTo(), const SizedBox(height: 12), _rules()],
        ),
      ),
    );
  }

  Widget _text(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.colors.muted)),
  );

  Widget _error(VoidCallback retry) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: InlineError(onRetry: retry));

  static const _loading = Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));

  Widget _connected() {
    final day = DateFormat('d MMM y', Localizations.localeOf(context).toLanguageTag());
    return SettingsSectionWidget(
      title: _tr('ai_connected'),
      children: ref.watch(connectedAppsProvider).when(
        loading: () => const [_loading],
        error: (_, _) => [_error(() => ref.invalidate(connectedAppsProvider))],
        data: (apps) => [
          if (apps.isEmpty) _text(_tr('ai_connected_none')),
          for (final app in apps)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: Icon(PhRegular.plugs, color: context.colors.income),
              title: Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(_tr('ai_since').replaceAll('{d}', day.format(app.since))),
              trailing: TextButton(
                onPressed: _busy ? null : () => _disconnect(app),
                child: Text(_tr('ai_disconnect')),
              ),
            ),
        ],
      ),
    );
  }

  Widget _howTo() {
    final theme = Theme.of(context);
    Widget step(int n, {Widget? below}) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: Text('$n.', style: theme.textTheme.bodyLarge)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(_tr('ai_step$n'), style: theme.textTheme.bodyLarge), ?below],
            ),
          ),
        ],
      ),
    );
    return SettingsSectionWidget(
      title: _tr('ai_how'),
      children: [
        step(
          1,
          below: Row(
            children: [
              const Expanded(child: SelectableText(mcpUrl)),
              IconButton(
                tooltip: _tr('ai_copy'),
                icon: const Icon(PhRegular.copy, size: 20),
                onPressed: () async {
                  await Clipboard.setData(const ClipboardData(text: mcpUrl));
                  if (mounted) _say(_tr('ai_copied'));
                },
              ),
            ],
          ),
        ),
        for (final n in [2, 3, 4]) step(n),
        _text(_tr('ai_tip')),
      ],
    );
  }

  Widget _rules() {
    final service = ref.read(agentTrainingServiceProvider);
    void reload() => ref.invalidate(agentTrainingListProvider);
    return SettingsSectionWidget(
      title: _tr('ai_rules'),
      children: [
        _text(_tr('ai_rules_body')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: TextField(
            controller: _rule,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _addRule(),
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: InputDecoration(
              labelText: _tr('ai_rule_add'),
              hintText: _tr('ai_rule_hint'),
              counterText: '',
              suffixIcon: IconButton(
                tooltip: _tr('ai_rule_add'),
                icon: const Icon(PhRegular.plus),
                onPressed: _busy ? null : _addRule,
              ),
            ),
          ),
        ),
        ...ref.watch(agentTrainingListProvider).when(
          loading: () => const [_loading],
          error: (_, _) => [_error(reload)],
          data: (all) => [
            for (final AgentTraining rule in all.where((r) => r.isInstruction))
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(rule.instructionText ?? ''),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: rule.isActive,
                      onChanged: _busy ? null : (v) => _run(() => service.toggleActive(rule.id, v), reload),
                    ),
                    IconButton(
                      tooltip: _tr('ai_rule_delete'),
                      icon: const Icon(PhRegular.trash, size: 20),
                      onPressed: _busy ? null : () => _run(() => service.deleteTrainingItem(rule.id), reload),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
