import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/color_service.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:url_launcher/url_launcher.dart';

const String _kofiUrl = 'https://ko-fi.com/shellzbb';

/// Donations through Ko-fi, opened by the support asks. They unlock nothing;
/// Habitt Plus is sold on the paywall, which this leads to as well.
class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  void _donate() {
    HapticFeedback.selectionClick();
    launchUrl(
      Uri.parse(_kofiUrl),
      mode: LaunchMode.externalApplication,
    ).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/paywall_background.png',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  _back(context),
                  const SizedBox(height: 16),
                  Text(
                    loc.paywallUpgradeTo,
                    textAlign: TextAlign.center,
                    style: _style(32, FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    loc.paywallSupportUs,
                    textAlign: TextAlign.center,
                    style: _style(16),
                  ),
                  const SizedBox(height: 35),
                  _donateCard(loc),
                  const SizedBox(height: 12),
                  Text(
                    loc.everyDonationHelpsSupportFutureUpdates,
                    textAlign: TextAlign.center,
                    style: _style(14),
                  ),
                  if (BillingService.canBuyPlus) ...[
                    const SizedBox(height: 32),
                    ValueListenableBuilder(
                      valueListenable: BillingService.plus,
                      builder:
                          (context, _, _) =>
                              BillingService.hasPlus
                                  ? const SizedBox.shrink()
                                  : NewDefaultButton(
                                    width: double.infinity,
                                    isGradient: false,
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderColor: Colors.white.withValues(
                                      alpha: 0.4,
                                    ),
                                    textColor: Colors.white,
                                    label: loc.plusGet,
                                    onPressed: () => openPaywall(context),
                                  ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Parts ────────────────────────────────────────────────

  static TextStyle _style(
    double size, [
    FontWeight weight = FontWeight.w500,
  ]) => TextStyle(color: Colors.white, fontSize: size, fontWeight: weight);

  Widget _back(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).maybePop(),
        child: SizedBox(
          width: 44,
          height: 48,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SvgPicture.asset(
              'assets/images/new-svg/back.svg',
              width: 20,
              height: 20,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _donateCard(AppLocalizations loc) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      spacing: 20,
      children: [
        Row(
          spacing: 20,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    loc.buyMeACoffee,
                    style: const TextStyle(
                      color: Color(0xFF0C0C0C),
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    loc.makeOneTimeDonationOfAnyAmount,
                    style: const TextStyle(
                      color: Color(0xFF7A7C81),
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            Image.asset(
              'assets/images/widget-images/coffee.png',
              excludeFromSemantics: true,
            ),
          ],
        ),
        NewDefaultButton(
          onPressed: _donate,
          label: loc.donate,
          color: BrandColors.greenTint,
          textColor: BrandColors.green,
          width: double.infinity,
        ),
      ],
    ),
  );
}
