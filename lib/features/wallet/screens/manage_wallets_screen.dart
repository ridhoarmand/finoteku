import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:finoteku/theme/ph_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../models/wallet.dart';
import '../providers/wallet_providers.dart';
import '../../../services/supabase_service.dart';
import '../widgets/wallet_card.dart';
import 'wallet_detail_screen.dart';
import '../wallet_style.dart';
import '../../../theme/app_theme.dart';
import '../widgets/wallet_empty_state.dart';
import '../widgets/wallet_form_dialog.dart';
import '../../../core/localization/app_localizations.dart';

/// Wallet list as a stack (cards overlap like in a real wallet) or as a plain list.
final walletStackedProvider = NotifierProvider<WalletStackedNotifier, bool>(WalletStackedNotifier.new);

class WalletStackedNotifier extends Notifier<bool> {
  static const _key = 'wallets_stacked';

  @override
  bool build() {
    SharedPreferences.getInstance().then((p) => state = p.getBool(_key) ?? true).ignore();
    return true;
  }

  void toggle() {
    state = !state;
    SharedPreferences.getInstance().then((p) => p.setBool(_key, state)).ignore();
  }
}

class ManageWalletsScreen extends ConsumerWidget {
  const ManageWalletsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentUser = ref.watch(currentUserProvider);
    final stacked = ref.watch(walletStackedProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(ref.tr(context, 'manage_wallets')),
        actions: [
          IconButton(
            tooltip: ref.tr(context, stacked ? 'wallet_view_list' : 'wallet_view_stack'),
            icon: Icon(stacked ? PhRegular.list : PhRegular.stack),
            onPressed: ref.read(walletStackedProvider.notifier).toggle,
          ),
          IconButton(
            tooltip: ref.tr(context, 'add'),
            icon: const Icon(PhRegular.plus),
            onPressed: () {
              // Check if user is authenticated before showing dialog
              final user = currentUser.value;
              if (user != null) {
                _showAddWalletDialog(context, ref);
              } else {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(ref.tr(context, 'login_required_continue'))));
              }
            },
          ),
        ],
      ),
      body: currentUser.when(
        data: (user) {
          if (user == null) {
            return Center(child: Text(ref.tr(context, 'login_required_short')));
          }

          final walletsAsync = ref.watch(walletsProvider(user.id));

          return walletsAsync.when(
            data: (wallets) {
              if (wallets.isEmpty) {
                return WalletEmptyState(onAdd: () => _showAddWalletDialog(context, ref));
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(walletsProvider(user.id)),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    // grouped by type, hidden wallets last
                    for (final (key, group) in [
                      for (final t in WalletType.values.where((t) => t != WalletType.debt))
                        (walletTypeKey(t), wallets.where((w) => !w.isHidden && w.type == t).toList()),
                      ('wallet_hidden', wallets.where((w) => w.isHidden && w.isMoney).toList()),
                    ])
                      if (group.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                          child: Text(
                            ref.tr(context, key),
                            style: theme.textTheme.titleSmall?.copyWith(color: context.colors.muted),
                          ),
                        ),
                        _WalletGroup(
                          stacked: stacked,
                          cards: [
                            for (final wallet in group)
                              WalletCard(
                                key: ValueKey(wallet.id),
                                wallet: wallet,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => WalletDetailScreen(
                                      userId: user.id,
                                      walletId: wallet.id,
                                      onAction: (action) => _handleMenuAction(context, ref, action, wallet, user.id),
                                    ),
                                  ),
                                ),
                                onAction: (action) => _handleMenuAction(context, ref, action, wallet, user.id),
                              ),
                          ],
                        ),
                      ],
                  ],
                ),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(PhRegular.warningCircle, size: 64, color: theme.colorScheme.error),
                  const SizedBox(height: 16),
                  Text(ref.tr(context, 'wallet_loading_error'), style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(error.toString(), style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(walletsProvider(user.id)),
                    child: Text(ref.tr(context, 'retry')),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(PhRegular.warningCircle, size: 64, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(ref.tr(context, 'wallet_auth_error'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(error.toString(), style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => ref.invalidate(currentUserProvider), child: Text(ref.tr(context, 'retry'))),
            ],
          ),
        ),
      ),
    );
  }

  // Wallet card & empty state extracted to widgets folder

  void _handleMenuAction(BuildContext context, WidgetRef ref, String action, Wallet wallet, String userId) async {
    final repo = ref.read(walletRepositoryProvider);
    switch (action) {
      case 'edit':
        _showEditWalletDialog(context, ref, wallet, userId);
        break;
      case 'activate':
      case 'deactivate':
        try {
          await repo.updateWallet(wallet.id, userId, UpdateWalletRequest(isHidden: action == 'deactivate'));
          refreshWalletProviders(ref);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  action == 'deactivate' ? ref.tr(context, 'wallet_now_hidden') : ref.tr(context, 'wallet_now_visible'),
                ),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
          }
        }
        break;
      case 'delete':
        _confirmDelete(context, ref, wallet, userId);
        break;
    }
  }

  void _showAddWalletDialog(BuildContext context, WidgetRef ref) {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WalletFormDialog(
          title: ref.tr(context, 'wallet_add'),
          onSave: (request) async {
            try {
              await ref.read(walletRepositoryProvider).createWallet(user.id, request as CreateWalletRequest);
              refreshWalletProviders(ref);
            } catch (e) {
              rethrow;
            }
          },
        ),
      ),
    );
  }

  void _showEditWalletDialog(BuildContext context, WidgetRef ref, Wallet wallet, String userId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WalletFormDialog(
          title: ref.tr(context, 'wallet_edit'),
          initialData: UpdateWalletRequest(
            name: wallet.name,
            balance: wallet.balance,
            currency: wallet.currency,
            icon: wallet.icon,
            isHidden: wallet.isHidden,
            details: WalletDetails.of(wallet),
          ),
          onSave: (request) async {
            try {
              await ref.read(walletRepositoryProvider).updateWallet(wallet.id, userId, request as UpdateWalletRequest);
              refreshWalletProviders(ref);
            } catch (e) {
              rethrow;
            }
          },
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Wallet wallet, String userId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(ref.tr(context, 'wallet_delete_title')),
        content: Text(
          '${ref.tr(context, 'wallet_delete_confirm_prefix')} "${wallet.name}"? ${ref.tr(context, 'wallet_irreversible_action')}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(ref.tr(context, 'cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () async {
              try {
                await ref.read(walletRepositoryProvider).deleteWallet(wallet.id, userId);
                if (context.mounted) {
                  Navigator.pop(context); // close dialog
                }
                refreshWalletProviders(ref);
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(ref.tr(context, 'wallet_deleted'))));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            },
            child: Text(ref.tr(context, 'delete')),
          ),
        ],
      ),
    );
  }
}

/// One type's cards. Stacked: each card shows only its top strip and the next one lies
/// over it, like cards in a wallet; tapping a strip pulls that card out (the last one
/// is always whole). Taps on a whole card go to the card itself.
class _WalletGroup extends StatefulWidget {
  final bool stacked;
  final List<WalletCard> cards;
  const _WalletGroup({required this.stacked, required this.cards});

  @override
  State<_WalletGroup> createState() => _WalletGroupState();
}

class _WalletGroupState extends State<_WalletGroup> {
  static const _peek = 64.0; // header row: logo, name, type
  int? _open;

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (!widget.stacked) return Column(children: cards);
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            clipBehavior: Clip.none, // the covered part must stay painted
            alignment: Alignment.topCenter,
            child: i == cards.length - 1 || i == _open
                ? cards[i]
                // paints the whole card but only takes [_peek] of height, so the next
                // card covers the rest
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _open = i);
                    },
                    child: SizedBox(
                      height: _peek,
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: IgnorePointer(child: cards[i]),
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}
