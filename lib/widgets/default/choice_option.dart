import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/animated_checkbox.dart';
import 'package:habitt/widgets/default/animated_radio.dart';
import 'package:provider/provider.dart';

/// One card of a "which one?" dialog: icon, title, description and a radio.
class ChoiceOption<T> extends StatelessWidget {
  const ChoiceOption({
    super.key,
    required this.icon,
    this.tinted = true,
    this.iconColor,
    this.checkbox = false,
    required this.title,
    required this.desc,
    required this.value,
    required this.groupValue,
    required this.onSelect,
  });

  /// Name of an SVG in `assets/images/new-svg`.
  final String icon;

  /// In the text colour; logos (Habitt Sync, Drive, iCloud) keep their own.
  final bool tinted;

  /// Tint other than the text colour.
  final Color? iconColor;

  /// A checkbox instead of the radio, where several can be picked.
  final bool checkbox;
  final String title;
  final String desc;
  final T value;
  final T groupValue;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final isSelected = value == groupValue;
    final iconSize = tinted ? 20.0 : 24.0;

    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(value),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? cp.main.withValues(alpha: 0.1) : cp.field,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected ? cp.main.withValues(alpha: 0.3) : cp.border,
            ),
          ),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cp.isDark ? cp.border : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  'assets/images/new-svg/$icon.svg',
                  width: iconSize,
                  height: iconSize,
                  colorFilter:
                      tinted
                          ? ColorFilter.mode(
                            iconColor ?? cp.text,
                            BlendMode.srcIn,
                          )
                          : null,
                ),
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
                    Text(
                      desc,
                      style: TextStyle(color: cp.greyText, fontSize: 14),
                    ),
                  ],
                ),
              ),
              checkbox
                  ? AnimatedCheckbox(
                    size: 24,
                    value: isSelected,
                    onChanged: (_) => onSelect(value),
                  )
                  : AnimatedRadio<T>(
                    value: value,
                    groupValue: groupValue,
                    onChanged: onSelect,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
