import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/scroll_edge_fade.dart';
import 'package:provider/provider.dart';

class NewDefaultDialog extends StatelessWidget {
  const NewDefaultDialog({
    super.key,
    this.child,
    this.title,
    this.primaryButtonLabel,
    this.primaryButtonEnabled = true,
    this.primaryButtonLoading = false,
    this.showSecondaryButton = true,
    this.secondaryButtonLabel,
    this.desc,
    this.onPrimaryButtonPressed,
    this.onSecondaryButtonPressed,
    this.primaryButtonColor,
    this.showCloseButton = false,
    this.onClose,
    this.headerAction,
    this.overrideDefaultButtons = false,
    this.tip,
    this.titleIcon,
    this.titleIconPath,
  });

  final Widget? child;
  final String? title;
  final String? desc;
  final String? secondaryButtonLabel;
  final String? primaryButtonLabel;
  final bool primaryButtonEnabled;

  /// Shows the loading circle in the main button; both buttons wait.
  final bool primaryButtonLoading;
  final bool showSecondaryButton;
  final VoidCallback? onPrimaryButtonPressed;
  final VoidCallback? onSecondaryButtonPressed;
  final Color? primaryButtonColor;

  final bool showCloseButton;
  final VoidCallback? onClose;

  // Custom widget in the header's trailing slot, e.g. a small Cancel button.
  final Widget? headerAction;
  final bool overrideDefaultButtons;
  final String? tip;

  final Widget? titleIcon;
  final String? titleIconPath;

  Widget _assetIcon(String path) =>
      path.toLowerCase().endsWith('.png')
          ? Image.asset(path)
          : SvgPicture.asset(path);

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final loc = AppLocalizations.of(context)!;

    final headerWidgets = <Widget>[
      if (titleIcon != null || titleIconPath != null)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(10),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: cp.isDark ? cp.field : cp.habitBg,
            shape: BoxShape.circle,
          ),
          child: titleIcon ?? _assetIcon(titleIconPath!),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  if (desc != null)
                    Text(
                      desc!,
                      style: TextStyle(color: cp.greyText, fontSize: 16),
                    ),
                ],
              ),
            ),
            if (showCloseButton)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: NewCircleButton(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(11),
                  svgPath: 'assets/images/new-svg/close.svg',
                  cnIcon: const CNSymbol('xmark', size: 14),
                  onPressed: () {
                    if (onClose != null) {
                      onClose!();
                    } else if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),
              )
            else if (headerAction != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: headerAction!,
              ),
          ],
        ),
      ),
    ];

    final contentWidgets = <Widget>[
      if (child != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: child!,
        ),
    ];

    // The header scrolls with the content, except when it holds the close
    // button or a header action: those have to stay reachable.
    final pinHeader = showCloseButton || headerAction != null;
    final scrolling =
        pinHeader ? contentWidgets : [...headerWidgets, ...contentWidgets];

    final footerWidgets = <Widget>[
      if (!overrideDefaultButtons)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              // Keyed: without keys a secondary button that appears takes
              // over the main one's state and both fade between colours.
              if (showSecondaryButton)
                Expanded(
                  key: const ValueKey('secondary'),
                  child: NewDefaultButton.secondary(
                    enabled: !primaryButtonLoading,
                    onPressed: () {
                      if (onSecondaryButtonPressed != null) {
                        onSecondaryButtonPressed!();
                      } else if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                    label: secondaryButtonLabel ?? loc.cancel,
                  ),
                ),
              Expanded(
                key: const ValueKey('primary'),
                child: NewDefaultButton.primary(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  enabled: primaryButtonEnabled,
                  isLoading: primaryButtonLoading,
                  color: primaryButtonColor,
                  onPressed: () {
                    if (onPrimaryButtonPressed != null) {
                      onPrimaryButtonPressed!();
                    } else if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                  label: primaryButtonLabel ?? loc.done,
                ),
              ),
            ],
          ),
        ),
      if (tip != null)
        Column(
          children: [
            Divider(color: cp.border, height: 0),
            SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                spacing: 8,
                children: [
                  SvgPicture.asset(
                    "assets/images/new-svg/tip.svg",
                    colorFilter: ColorFilter.mode(
                      cp.isDark ? cp.lightGreyText : cp.greyText,
                      BlendMode.srcIn,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      tip!,
                      style: TextStyle(
                        color: cp.isDark ? cp.lightGreyText : cp.greyText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
    ];

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).padding.bottom + keyboardInset + 16,
      ),
      // The card keeps its place, bounded by the sheet height. Only the
      // middle scrolls (fading at its edges), buttons and tip stay put.
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: cp.isDark ? cp.habitBg : cp.bg,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pinHeader)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: headerWidgets,
                ),
              ),
            if (scrolling.isNotEmpty)
              Flexible(
                child: ScrollEdgeFade(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      top: 20,
                      bottom: footerWidgets.isEmpty ? 20 : 0,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 20,
                      children: scrolling,
                    ),
                  ),
                ),
              ),
            if (footerWidgets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: footerWidgets,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
