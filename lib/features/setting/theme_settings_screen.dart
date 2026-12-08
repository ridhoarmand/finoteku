import 'package:flutter/material.dart';
import 'package:finoteku/theme/ph_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_provider.dart';
import '../../core/localization/app_localizations.dart';

class ThemeSettingsScreen extends ConsumerWidget {
  const ThemeSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    String t(String key) => ref.tr(context, key);

    return Scaffold(
      appBar: AppBar(
        title: Text(t('theme_settings')),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(PhRegular.arrowLeft),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Theme Options
            Text(
              t('choose_theme'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t('choose_theme_sub'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),

            // Theme Options Cards
            _buildThemeOption(
              context,
              theme,
              ThemeMode.light,
              themeMode,
              PhRegular.sun,
              t('light_mode'),
              t('light_mode_sub'),
              () => ref.read(themeModeProvider.notifier).setLightMode(),
            ),
            const SizedBox(height: 4),

            _buildThemeOption(
              context,
              theme,
              ThemeMode.dark,
              themeMode,
              PhRegular.moon,
              t('dark_mode_full'),
              t('dark_mode_full_sub'),
              () => ref.read(themeModeProvider.notifier).setDarkMode(),
            ),
            const SizedBox(height: 4),

            _buildThemeOption(
              context,
              theme,
              ThemeMode.system,
              themeMode,
              PhRegular.circleHalf,
              t('system_default'),
              t('system_default_sub'),
              () => ref.read(themeModeProvider.notifier).setSystemMode(),
            ),
            const SizedBox(height: 24),
            Text(t('accent_title'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(t('accent_sub'), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 16,
              children: [for (final a in AppAccent.values) _accentOption(context, ref, a, t('accent_${a.name}'))],
            ),
          ],
        ),
      ),
    );
  }

  /// A swatch in the accent as it looks in the current brightness, with its name.
  Widget _accentOption(BuildContext context, WidgetRef ref, AppAccent a, String name) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final selected = ref.watch(accentProvider) == a;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => ref.read(accentProvider.notifier).set(a),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: dark ? a.dark : a.light,
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? theme.colorScheme.onSurface : Colors.transparent, width: 3),
                ),
                child: selected ? Icon(PhRegular.check, color: dark ? a.onDark : Colors.white) : null,
              ),
              const SizedBox(height: 6),
              Text(
                name,
                style: theme.textTheme.labelMedium?.copyWith(fontWeight: selected ? FontWeight.w700 : null),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    ThemeData theme,
    ThemeMode mode,
    ThemeMode currentMode,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final isSelected = mode == currentMode;

    return Card(
      elevation: isSelected ? 3 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.0),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected ? theme.colorScheme.primary : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(
                  PhFill.checkCircle,
                  color: theme.colorScheme.primary,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
