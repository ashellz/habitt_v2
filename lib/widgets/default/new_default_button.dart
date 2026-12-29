import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

enum _ButtonVariant {
  custom,
  primary,
  secondary,
  primarySmall,
  secondarySmall,
  circle,
}

class NewDefaultButton extends StatelessWidget {
  const NewDefaultButton({
    super.key,
    required this.onPressed,
    this.label,
    this.enabled = true,
    this.color,
    this.textColor,
    this.textStyle,
    this.isLoading = false,
    this.prefix,
    this.height = 52,
    this.width,
    this.isGradient = true,
    this.child,
    this.padding,
    this.borderColor,
  }) : _variant = _ButtonVariant.custom;

  const NewDefaultButton.primary({
    super.key,
    required this.onPressed,
    this.label,
    this.enabled = true,
    this.isLoading = false,
    this.prefix,
    this.height = 52,
    this.child,
    this.padding = const EdgeInsets.only(),
    this.textColor,
    this.textStyle,
    this.color,
    this.width,
    this.borderColor,
  }) : isGradient = true,
       _variant = _ButtonVariant.primary;

  const NewDefaultButton.secondary({
    super.key,
    required this.onPressed,
    this.label,
    this.enabled = true,
    this.isLoading = false,
    this.prefix,
    this.height = 52,
    this.child,
    this.padding = const EdgeInsets.only(),
    this.textColor,
    this.textStyle,
    this.width,
    this.color,
    this.borderColor,
  }) : isGradient = false,
       _variant = _ButtonVariant.secondary;

  const NewDefaultButton.primarySmall({
    super.key,
    required this.onPressed,
    required this.label,
    this.enabled = true,
    this.isLoading = false,
    this.prefix,
    this.width = 66,
    this.height = 36,
    this.child,
    this.textColor,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
    this.borderColor,
  }) : color = null,
       isGradient = true,
       _variant = _ButtonVariant.primarySmall;

  const NewDefaultButton.secondarySmall({
    super.key,
    required this.onPressed,
    this.label,
    this.enabled = true,
    this.isLoading = false,
    this.prefix,
    this.width = 66,
    this.height = 36,
    this.child,
    this.textColor,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
    this.color,
    this.borderColor,
  }) : isGradient = false,
       _variant = _ButtonVariant.secondarySmall;

  const NewDefaultButton.circle({
    super.key,
    required this.onPressed,
    this.label,
    this.enabled = true,
    this.isLoading = false,
    this.prefix,
    this.width = 36,
    this.height = 36,
    this.child,
    this.textColor,
    this.textStyle,
    this.padding = const EdgeInsets.all(10),
    this.borderColor,
  }) : color = null,
       isGradient = false,
       _variant = _ButtonVariant.circle;

  final Function? onPressed;
  final String? label;
  final bool enabled;
  final Color? color;
  final Color? textColor;
  final TextStyle? textStyle;
  final bool isLoading;
  final Widget? prefix;
  final _ButtonVariant _variant;
  final double height;
  final double? width;
  final bool isGradient;
  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    final Gradient? effectiveGradient =
        isGradient
            ? LinearGradient(
              begin: const Alignment(0.09, 0.11),
              end: const Alignment(0.86, 0.90),
              colors:
                  color != null
                      ? [color!, color!]
                      : [cp.mainButtonLeftGradient, cp.mainButtonRightGradient],
            )
            : null;

    Color buttonColor;
    switch (_variant) {
      case _ButtonVariant.primary:
        buttonColor = color ?? cp.main;
        break;
      case _ButtonVariant.secondary:
        buttonColor = color ?? cp.secondaryButton;
        break;
      case _ButtonVariant.custom:
        buttonColor = color ?? cp.main;
        break;
      case _ButtonVariant.primarySmall:
        buttonColor = cp.main;
        break;
      case _ButtonVariant.secondarySmall:
        buttonColor = color ?? cp.secondaryButton;
        break;
      case _ButtonVariant.circle:
        buttonColor = cp.main;
        break;
    }

    final bool isMainButtonVariant =
        _variant == _ButtonVariant.custom ||
        _variant == _ButtonVariant.primary ||
        _variant == _ButtonVariant.primarySmall ||
        _variant == _ButtonVariant.circle;
    // Red (destructive) buttons always use white text, in light and dark mode.
    final bool isDestructiveColor =
        !isGradient && (buttonColor == cp.fail || buttonColor == cp.error);
    final Color resolvedTextColor =
        textColor ??
        (isDestructiveColor
            ? Colors.white
            : (isMainButtonVariant ? cp.bg : cp.text));
    const transitionDuration = Duration(milliseconds: 200);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1 : 0.5,
      child: AnimatedSize(
        duration: transitionDuration,
        curve: Curves.easeInOut,
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: transitionDuration,
          height: height,
          width: width,
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            gradient: effectiveGradient,
            color: isGradient ? null : buttonColor,
            borderRadius: BorderRadius.circular(24),
            border:
                borderColor != null
                    ? Border.all(color: borderColor!, width: 1)
                    : null,
          ),
          child: IgnorePointer(
            ignoring: !enabled,
            child: ElevatedButton(
              onPressed: () => enabled && !isLoading ? onPressed?.call() : null,
              style: ButtonStyle(
                splashFactory: isAndroid ? null : NoSplash.splashFactory,
                elevation: const WidgetStatePropertyAll(0),
                overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
                  if (!states.contains(WidgetState.pressed)) {
                    return null;
                  }

                  if (isAndroid) {
                    return null;
                  }

                  return cp.bg.withValues(alpha: 0.2);
                }),
                backgroundColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                shadowColor: const WidgetStatePropertyAll(Colors.transparent),
                shape: const WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                ),
                minimumSize: WidgetStatePropertyAll(Size(0, height)),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: WidgetStatePropertyAll(
                  padding ?? const EdgeInsets.symmetric(horizontal: 20),
                ),
              ),
              child:
                  isLoading
                      ? SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            resolvedTextColor,
                          ),
                        ),
                      )
                      : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (prefix != null) ...[
                            prefix!,
                            SizedBox(
                              width:
                                  _variant == _ButtonVariant.secondarySmall ||
                                          _variant ==
                                              _ButtonVariant.primarySmall
                                      ? 8
                                      : 10,
                            ),
                          ],
                          if (child != null)
                            child!
                          else if (label != null)
                            Flexible(
                              child: Text(
                                label!,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style:
                                    textStyle ??
                                    TextStyle(
                                      color: resolvedTextColor,
                                      fontSize:
                                          _variant ==
                                                      _ButtonVariant
                                                          .primarySmall ||
                                                  _variant ==
                                                      _ButtonVariant
                                                          .secondarySmall
                                              ? 14
                                              : 18,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                        ],
                      ),
            ),
          ),
        ),
      ),
    );
  }
}
