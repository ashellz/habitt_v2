import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

/// A reminder as it will look in the notification shade.
class NotificationPreview extends StatelessWidget {
  const NotificationPreview({
    super.key,
    required this.emoji,
    required this.time,
    required this.title,
    required this.body,
    this.action,
  });

  final String emoji;
  final String time;
  final String title;
  final String body;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return OnboardingCard(
      filled: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cp.bg, shape: BoxShape.circle),
            child: Text(emoji, style: const TextStyle(fontSize: 16)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Habitt',
                        style: TextStyle(color: cp.greyText, fontSize: 12),
                      ),
                    ),
                    Text(
                      time,
                      style: TextStyle(color: cp.greyText, fontSize: 12),
                    ),
                  ],
                ),
                Text(
                  title,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(body, style: TextStyle(color: cp.greyText, fontSize: 14)),
                if (action != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      action!,
                      style: TextStyle(
                        color: cp.main,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
