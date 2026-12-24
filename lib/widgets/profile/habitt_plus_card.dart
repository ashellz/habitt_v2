import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/expand_from_widget_route.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/paywall/plus_devices_section.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Habitt Plus on the profile: the way to the paywall, or the plan the user
/// has.
class HabittPlusCard extends StatelessWidget {
  const HabittPlusCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: BillingService.plus,
    builder: (_, _, _) {
      if (BillingService.hasPlus) return const _ActiveCard();
      return BillingService.canBuyPlus
          ? const _OfferCard()
          : const SizedBox.shrink();
    },
  );
}

// ─── Offer ──────────────────────────────────────────────────

class _OfferCard extends StatefulWidget {
  const _OfferCard();

  @override
  State<_OfferCard> createState() => _OfferCardState();
}

class _OfferCardState extends State<_OfferCard>
    with SingleTickerProviderStateMixin {
  final GlobalKey _cardKey = GlobalKey();
  bool _hidden = false;

  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final Animation<double> _shineValue = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 50),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 50),
  ]).animate(_shine);
  Timer? _shineTimer;

  @override
  void initState() {
    super.initState();
    _shine.forward();
    _shineTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) _shine.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _shineTimer?.cancel();
    _shine.dispose();
    super.dispose();
  }

  void _open() {
    final loc = AppLocalizations.of(context)!;
    Navigator.of(context).push(
      ExpandFromWidgetRoute<void>(
        sourceKey: _cardKey,
        builder: (_) => const PaywallPage(),
        closedBackground: _background(),
        closedForeground: _foreground(loc),
        onSourceHiddenChanged: (hidden) {
          if (mounted && _hidden != hidden) setState(() => _hidden = hidden);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: _open,
      // Hidden (but still laid out) while the paywall grows out of / shrinks
      // back into it, so it doesn't show twice.
      child: Opacity(
        opacity: _hidden ? 0 : 1,
        child: ClipRRect(
          key: _cardKey,
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned.fill(child: _background()),
              _foreground(AppLocalizations.of(context)!),
            ],
          ),
        ),
      ),
    ),
  );

  // shared with the transition into the paywall
  Widget _background() => Image.asset(
    'assets/images/widget-images/premium-widget.png',
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  );

  Widget _foreground(AppLocalizations loc) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    child: Row(
      spacing: 14,
      children: [
        SizedBox.square(
          dimension: 48,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/widget-images/gem.png',
                  excludeFromSemantics: true,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: AnimatedBuilder(
                  animation: _shineValue,
                  builder:
                      (_, child) => Transform.rotate(
                        angle: _shineValue.value * 0.4,
                        child: Transform.scale(
                          scale: _shineValue.value,
                          child: child,
                        ),
                      ),
                  child: const Icon(Icons.star, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                loc.plusGet,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                loc.plusCardDesc,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        // the app's usual "opens something" mark
        RotatedBox(
          quarterTurns: 2,
          child: SvgPicture.asset(
            'assets/images/new-svg/back.svg',
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
        ),
      ],
    ),
  );
}

// ─── Plan ───────────────────────────────────────────────────

class _ActiveCard extends StatefulWidget {
  const _ActiveCard();

  @override
  State<_ActiveCard> createState() => _ActiveCardState();
}

class _ActiveCardState extends State<_ActiveCard> with WidgetsBindingObserver {
  ActivePlus? _plan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // it may have been cancelled in the store meanwhile
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final plan = await BillingService.activePlus();
    if (mounted && plan != null) setState(() => _plan = plan);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final plan = _plan;
    final period = switch (plan?.period) {
      PlusPeriod.yearly => loc.paywallYearly,
      PlusPeriod.monthly => loc.paywallMonthly,
      PlusPeriod.lifetime => loc.paywallLifetime,
      null => null,
    };
    final expires = switch (plan?.expires) {
      final date? => DateFormat.yMMMd(loc.localeName).format(date),
      null => null,
    };
    final manage = plan?.managementUrl;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: cp.widget,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cp.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          Row(
            spacing: 14,
            children: [
              Image.asset(
                'assets/images/widget-images/gem.png',
                width: 44,
                height: 44,
                excludeFromSemantics: true,
              ),
              Expanded(child: _texts(cp, 'Habitt Plus', loc.plusActiveDesc)),
            ],
          ),
          if (plan != null && period != null) ...[
            Divider(color: cp.border, height: 0),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: _texts(
                    cp,
                    loc.currentPlan,
                    expires == null
                        ? null
                        : plan.willRenew
                        ? loc.renewsOn(expires)
                        : loc.plusEndsOn(expires),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: ShapeDecoration(
                    color: cp.mainTint,
                    shape: StadiumBorder(
                      side: BorderSide(color: cp.mainBorder),
                    ),
                  ),
                  child: Text(
                    period,
                    style: TextStyle(color: cp.main, fontSize: 16),
                  ),
                ),
              ],
            ),
          ],
          const PlusDevicesSection(),
          // nothing to manage about a one-time purchase
          if (manage != null && plan?.period != PlusPeriod.lifetime)
            NewDefaultButton.secondary(
              height: 44,
              label: loc.paywallManageSubscription,
              onPressed:
                  () =>
                      launchUrl(
                        Uri.parse(manage),
                        mode: LaunchMode.externalApplication,
                      ).ignore(),
            ),
        ],
      ),
    );
  }

  Widget _texts(ColorProvider cp, String title, String? desc) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(
        title,
        style: TextStyle(
          color: cp.text,
          fontSize: 18,
          fontWeight: FontWeight.w500,
        ),
      ),
      if (desc != null)
        Text(desc, style: TextStyle(color: cp.greyText, fontSize: 14)),
    ],
  );
}
