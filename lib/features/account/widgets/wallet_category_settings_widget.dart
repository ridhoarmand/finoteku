import 'package:flutter/material.dart';
import 'package:finoteku/theme/ph_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../routes/app_routes.dart';
import 'settings_section_widget.dart';
import '../../../core/localization/app_localizations.dart';

class WalletCategorySettingsWidget extends ConsumerWidget {
  const WalletCategorySettingsWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SettingsSectionWidget(
      title: ref.tr(context, 'wallet_categories_section'),
      children: [
        SettingsTileWidget(
          icon: PhRegular.wallet,
          title: ref.tr(context, 'manage_wallets'),
          subtitle: ref.tr(context, 'manage_wallets_sub'),
          onTap: () {
            context.push(AppRoutes.manageWallets);
          },
        ),
        SettingsTileWidget(
          icon: PhRegular.repeat,
          title: ref.tr(context, 'sub_title'),
          subtitle: ref.tr(context, 'sub_sub'),
          onTap: () => context.push(AppRoutes.subscriptions),
        ),
        SettingsTileWidget(
          icon: PhRegular.handshake,
          title: ref.tr(context, 'debt_title'),
          subtitle: ref.tr(context, 'debt_sub'),
          onTap: () => context.push(AppRoutes.debts),
        ),
        SettingsTileWidget(
          icon: PhRegular.squaresFour,
          title: ref.tr(context, 'manage_categories'),
          subtitle: ref.tr(context, 'manage_categories_sub'),
          onTap: () {
            context.push(AppRoutes.manageCategories);
          },
        ),
      ],
    );
  }
}
