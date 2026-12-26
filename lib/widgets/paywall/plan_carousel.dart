import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/services/color_service.dart';

/// The plans side by side with dots under them. A tapped card is selected and
/// scrolls to the middle.
class PlanCarousel extends StatefulWidget {
  const PlanCarousel({
    super.key,
    required this.plans,
    required this.selected,
    required this.onSelected,
  });

  final List<PlusPlan> plans;
  final PlusPlan selected;
  final ValueChanged<PlusPlan> onSelected;

  @override
  State<PlanCarousel> createState() => _PlanCarouselState();
}

class _PlanCarouselState extends State<PlanCarousel> {
  late final List<GlobalKey> _keys = [
    for (final _ in widget.plans) GlobalKey(),
  ];

  void _select(int index) {
    widget.onSelected(widget.plans[index]);
    final card = _keys[index].currentContext;
    if (card == null) return;
    // only this row: the page around it scrolls as well and stays put
    Scrollable.of(card).position.ensureVisible(
      card.findRenderObject()!,
      alignment: 0.5,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final plans = widget.plans;
    final saving = PlusPlan.yearlySaving(plans);

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          // the badge stands out at the top
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          // the cards grow with the text and stay equally high
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                for (final (i, plan) in plans.indexed)
                  _PlanCard(
                    key: _keys[i],
                    plan: plan,
                    saving: plan.period == PlusPeriod.yearly ? saving : null,
                    selected: plan == widget.selected,
                    onTap: () => _select(i),
                  ),
              ],
            ),
          ),
        ),
        if (plans.length > 1) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              for (final plan in plans)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeInOut,
                  width: plan == widget.selected ? 24 : 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: plan == widget.selected ? 1 : 0.4,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    super.key,
    required this.plan,
    required this.saving,
    required this.selected,
    required this.onTap,
  });

  final PlusPlan plan;
  final int? saving;
  final bool selected;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final (name, period) = switch (plan.period) {
      PlusPeriod.yearly => (loc.paywallYearly, loc.paywallPerYear),
      PlusPeriod.monthly => (loc.paywallMonthly, loc.paywallPerMonth),
      PlusPeriod.lifetime => (loc.paywallLifetime, null),
    };

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: _duration,
              width: 245,
              constraints: const BoxConstraints(minHeight: 124),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: selected ? 0.16 : 0),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: selected ? 1 : 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── Name ─────────────────────────────────
                  Row(
                    children: [
                      Expanded(child: Text(name, style: _style(18))),
                      AnimatedOpacity(
                        duration: _duration,
                        opacity: selected ? 1 : 0,
                        child: SvgPicture.asset(
                          'assets/images/new-svg/check-on-light.svg',
                          width: 24,
                          height: 24,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // ─── Price ────────────────────────────────
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        text: plan.priceString,
                        style: _style(32),
                        children: [
                          if (period != null)
                            TextSpan(
                              text: ' $period',
                              style: _style(16, FontWeight.w400),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // ─── Trial ────────────────────────────────
                  // only some plans have one: a pill, so it stands out
                  if (plan.trialDays > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        loc.plusTrialDays(plan.trialDays),
                        style: _style(14),
                      ),
                    ),
                  ] else if (plan.period == PlusPeriod.lifetime)
                    Text(loc.paywallOneTimePurchase, style: _style(14))
                  else if (plan.period == PlusPeriod.monthly)
                    Text(loc.plusMonthlyDesc, style: _style(14)),
                ],
              ),
            ),
            if (plan.period == PlusPeriod.yearly)
              Positioned(
                left: 16,
                top: -14,
                child: _badge(
                  saving == null ? loc.paywallBestValue : loc.plusSave(saving!),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static TextStyle _style(
    double size, [
    FontWeight weight = FontWeight.w500,
  ]) => TextStyle(color: Colors.white, fontSize: size, fontWeight: weight);

  Widget _badge(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: BrandColors.green,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}
