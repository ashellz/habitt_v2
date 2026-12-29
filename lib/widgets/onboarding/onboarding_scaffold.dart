import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:provider/provider.dart';

/// The frame every onboarding step after the welcome shares: back button and
/// progress bar, title, scrolling content and the buttons at the bottom.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.progress,
    required this.onBack,
    required this.title,
    this.subtitle,
    required this.children,
    this.footerNote,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final double progress;

  /// Null where there is nothing to go back to.
  final VoidCallback? onBack;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// Small grey line above the main button. Keeps its height while empty.
  final String? footerNote;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Scaffold(
      backgroundColor: cp.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // stays in place while the steps slide under it
            Hero(
              tag: 'onboardingHeader',
              flightShuttleBuilder: _flyHeader,
              child: _OnboardingHeader(progress: progress, onBack: onBack),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: cp.text,
                      fontSize: 28,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: cp.greyText,
                        fontSize: 16,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ...children,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (footerNote != null) ...[
                    SizedBox(
                      height: 18,
                      child: Text(
                        footerNote!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cp.greyText, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (primaryLabel != null)
                    NewDefaultButton.primary(
                      label: primaryLabel,
                      enabled: onPrimary != null,
                      onPressed: onPrimary,
                    ),
                  if (secondaryLabel != null) ...[
                    const SizedBox(height: 4),
                    OnboardingTextButton(
                      label: secondaryLabel!,
                      onPressed: onSecondary,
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
}

/// Only the bar moves during a step change, from the old value to the new one.
Widget _flyHeader(
  BuildContext context,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  _OnboardingHeader header(BuildContext hero) =>
      (hero.widget as Hero).child as _OnboardingHeader;

  final from = header(fromContext);
  final to = header(toContext);
  // the animation runs from 1 to 0 on the way back
  final push = direction == HeroFlightDirection.push;
  final tween = Tween(
    begin: push ? from.progress : to.progress,
    end: push ? to.progress : from.progress,
  ).chain(CurveTween(curve: Curves.easeInOut));

  return Material(
    type: MaterialType.transparency,
    child: AnimatedBuilder(
      animation: animation,
      builder:
          (_, __) => _OnboardingHeader(
            progress: tween.evaluate(animation),
            onBack: to.onBack,
          ),
    ),
  );
}

/// The back button and the progress bar.
class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({required this.progress, required this.onBack});

  final double progress;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // the arrow lines up with the text below, its tap area
            // reaches into the side padding
            if (onBack == null)
              const SizedBox(width: 28)
            else
              Transform.translate(
                offset: const Offset(-12, 0),
                child: Semantics(
                  button: true,
                  label: loc.back,
                  child: GestureDetector(
                    key: const Key('onboardingBack'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onBack,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: cp.text,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  color: cp.main,
                  backgroundColor: cp.border,
                ),
              ),
            ),
            const SizedBox(width: 28),
          ],
        ),
      ),
    );
  }
}

/// The quiet grey button under the main one.
class OnboardingTextButton extends StatelessWidget {
  const OnboardingTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return SizedBox(
      height: 44,
      child: TextButton(
        onPressed: onPressed,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: cp.greyText,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// A habit's emoji in a circle.
class OnboardingEmoji extends StatelessWidget {
  const OnboardingEmoji(this.emoji, {super.key, this.size = 42});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: cp.field, shape: BoxShape.circle),
      child: Text(emoji, style: TextStyle(fontSize: size / 2)),
    );
  }
}

/// A bordered card with the app's corner radius.
class OnboardingCard extends StatelessWidget {
  const OnboardingCard({
    super.key,
    required this.child,
    this.filled = false,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final bool filled;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: filled ? cp.field : null,
        border: Border.all(color: cp.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}

/// An empty icon slot so SVG icons render the same size everywhere.
Widget onboardingSvg(String name, Color color, {double size = 20}) =>
    SvgPicture.asset(
      'assets/images/new-svg/$name.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );

/// Emoji, title and a line of text in a filled card.
class OnboardingInfoCard extends StatelessWidget {
  const OnboardingInfoCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.desc,
  });

  final String emoji;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return OnboardingCard(
      filled: true,
      padding: const EdgeInsets.all(16),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cp.bg, shape: BoxShape.circle),
            child: Text(emoji, style: const TextStyle(fontSize: 20)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(desc, style: TextStyle(color: cp.greyText, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
