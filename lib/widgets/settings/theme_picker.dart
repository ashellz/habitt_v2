import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/app_theme.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/theme_catalog.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/support/support_row.dart';
import 'package:provider/provider.dart';

/// The accent themes as swatch chips, each drawn in the current light/dark mode
/// so the choice previews what the app will look like. All but the Habitt green
/// need Plus; a theme picked before that stays.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final asksHidden = context.select<SupportProvider, bool>(
      (s) => s.asksHidden,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text(
          loc.themeSettingTitle,
          style: TextStyle(
            color: cp.lightGreyText,
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: BillingService.plus,
          builder:
              (context, _, _) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final theme in ThemeCatalog.all)
                    _ThemeChip(
                      theme: theme,
                      name: _themeName(loc, theme),
                      selected: cp.theme.id == theme.id,
                      locked: _isLocked(cp, theme),
                      onTap: () => _pick(context, cp, theme),
                    ),
                ],
              ),
        ),
        // ─── Support ──────────────────────────────────────
        if (!asksHidden) ...[
          Divider(color: cp.border, height: 0),
          const SupportRow(),
        ],
      ],
    );
  }

  bool _isLocked(ColorProvider cp, AppTheme theme) =>
      BillingService.plusLocked &&
      theme.id != ThemeCatalog.habitt.id &&
      theme.id != cp.theme.id;

  Future<void> _pick(
    BuildContext context,
    ColorProvider cp,
    AppTheme theme,
  ) async {
    if (cp.theme.id == theme.id) return;
    HapticFeedback.selectionClick();
    if (_isLocked(cp, theme) &&
        !await openPaywall(context, PaywallReason.themes)) {
      return;
    }
    cp.setTheme(theme);
  }

  String _themeName(AppLocalizations loc, AppTheme theme) => switch (theme.id) {
    'lagoon' => loc.themeNameLagoon,
    'ocean' => loc.themeNameOcean,
    'indigo' => loc.themeNameIndigo,
    'violet' => loc.themeNameViolet,
    'orchid' => loc.themeNameOrchid,
    _ => loc.themeNameHabitt,
  };
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.theme,
    required this.name,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final AppTheme theme;
  final String name;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    // the chip shows its own accent, not the active one
    final accent = theme.accent(isDark: cp.isDark).main;

    return Semantics(
      button: true,
      selected: selected,
      label: name,
      hint: locked ? AppLocalizations.of(context)!.plusNeeded : null,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: _duration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: ShapeDecoration(
            color:
                selected ? accent.withValues(alpha: 0.1) : Colors.transparent,
            shape: StadiumBorder(
              side: BorderSide(color: selected ? accent : cp.border, width: 1),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              Text(
                name,
                style: TextStyle(
                  color: selected ? cp.text : cp.lightGreyText,
                  fontSize: 16,
                ),
              ),
              if (locked)
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: cp.lightGreyText,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
