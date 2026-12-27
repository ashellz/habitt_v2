import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/habit_widget/text_icon.dart';
import 'package:habitt/widgets/stats/value_blur_cloud.dart';
import 'package:provider/provider.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.title,
    required this.value,
    this.iconPath,
    this.iconColor,
    this.emoji,
    this.subtitle,
    this.fullWidth = false,
    this.cloudProgress,
    this.leading,
    this.placeholder,
  }) : assert(iconPath != null || emoji != null || leading != null);

  final String title;
  final String value;
  final String? iconPath;

  /// For an icon that isn't drawn in its own colours.
  final Color? iconColor;

  /// A habit's emoji in place of [iconPath].
  final String? emoji;

  /// A caption under the value.
  final String? subtitle;
  final bool fullWidth;
  final double? cloudProgress;

  /// In place of the whole icon circle.
  final Widget? leading;

  /// In place of [value] and [subtitle], for a result that isn't shown.
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: ShapeDecoration(
        color: cp.bg,
        shape: RoundedRectangleBorder(
          side: BorderSide(width: 1, color: cp.border),
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          leading ??
              Container(
                width: 34,
                height: 34,
                decoration: ShapeDecoration(
                  color: cp.field,
                  shape: const OvalBorder(),
                ),
                padding: const EdgeInsets.all(7),
                child:
                    emoji != null
                        ? TextIcon(emoji!, size: 20)
                        : SvgPicture.asset(
                          iconPath!,
                          colorFilter:
                              iconColor == null
                                  ? null
                                  : ColorFilter.mode(
                                    iconColor!,
                                    BlendMode.srcIn,
                                  ),
                        ),
              ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(color: cp.lightGreyText, fontSize: 13),
                ),
                const SizedBox(height: 2),
                if (placeholder != null)
                  placeholder!
                else
                  ValueBlurCloud(
                    progress: cloudProgress,
                    borderRadius: BorderRadius.circular(8),
                    child: Text(
                      value,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                if (subtitle != null && placeholder == null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cp.lightGreyText, fontSize: 13),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
