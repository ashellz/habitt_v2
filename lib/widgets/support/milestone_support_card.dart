import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/util/support_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/support/support_heart.dart';
import 'package:provider/provider.dart';

/// The support ask inside the streak celebration at the 7- and 30-day
/// milestones. Deliberately unlike the main-page banner: centred and
/// streak-orange with an outlined button. It adds no animation of its own, and collapses if the user says they already donated.
class MilestoneSupportCard extends StatelessWidget {
  const MilestoneSupportCard({super.key, required this.onDonated});

  final VoidCallback onDonated;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final hidden = context.select<SupportProvider, bool>((s) => s.asksHidden);
    final loc = AppLocalizations.of(context)!;

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child:
          hidden
              ? const SizedBox(width: double.infinity)
              : Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: ShapeDecoration(
                  color: cp.orange100,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: cp.orange200),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    // ─── Message ──────────────────────────────────
                    const Center(child: SupportHeart()),
                    Text(
                      loc.supportMilestoneText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                    // ─── Actions ──────────────────────────────────
                    // outlined, so the dialog keeps one solid button
                    NewDefaultButton(
                      height: 44,
                      isGradient: false,
                      color: Colors.transparent,
                      borderColor: cp.orange300,
                      textColor: cp.orange300,
                      label: loc.supportSeeWays,
                      onPressed: () => openSupportPage(context, popFirst: true),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onDonated,
                      child: SizedBox(
                        height: 28,
                        child: Center(
                          child: Text(
                            loc.supportAlreadyDonated,
                            style: TextStyle(
                              color: cp.greyText,
                              fontSize: 14,
                              decoration: TextDecoration.underline,
                              decorationColor: cp.greyText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    );
  }
}
