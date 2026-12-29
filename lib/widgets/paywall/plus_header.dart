import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/util/paywall_navigator.dart';

/// "Upgrade to Plus", a sentence and what Plus unlocks, on the paywall's blue
/// and green background.
class PlusHeader extends StatelessWidget {
  const PlusHeader({super.key, required this.reason});

  final PaywallReason reason;

  /// The feature the user tapped first, the rest in the usual order.
  List<(Widget, String)> _benefits(AppLocalizations loc) {
    final sync = (_svg('switch'), loc.plusBenefitSync);
    final insights = (_svg('stats'), loc.plusBenefitInsights);
    final themes = (
      const Icon(Icons.palette_outlined, size: 20, color: Colors.white),
      loc.plusBenefitThemes,
    );
    final sounds = (_svg('notifications'), loc.plusBenefitSounds);
    final first = switch (reason) {
      PaywallReason.sync || PaywallReason.syncEnded => sync,
      PaywallReason.themes => themes,
      PaywallReason.sounds => sounds,
      _ => insights,
    };
    return {first, insights, sync, themes, sounds}.toList();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ─── Title ────────────────────────────────────────
        Semantics(
          header: true,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                loc.plusUpgradeTo,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _gemPill(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            switch (reason) {
              PaywallReason.onboarding => loc.plusOnboardingDesc,
              PaywallReason.syncEnded => loc.plusSyncEndedDesc,
              _ => loc.plusTagline,
            },
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              // the only one that is more than a sentence
              fontSize: reason == PaywallReason.syncEnded ? 16 : 18,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: 24),
        // ─── Benefits ─────────────────────────────────────
        for (final (i, (icon, text)) in _benefits(loc).indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          _benefit(icon, text),
        ],
      ],
    );
  }

  static Widget _svg(String name) => SvgPicture.asset(
    'assets/images/new-svg/$name.svg',
    width: 20,
    height: 20,
    colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
  );

  Widget _gemPill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Image.asset(
          'assets/images/widget-images/gem.png',
          width: 24,
          height: 24,
          excludeFromSemantics: true,
        ),
        const Text(
          'Plus',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _benefit(Widget icon, String text) => Row(
    spacing: 12,
    children: [
      Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: icon,
      ),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}
