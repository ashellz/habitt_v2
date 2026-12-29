import 'package:flutter/material.dart';
import 'package:habitt/widgets/default/new_default_button.dart';

/// Two answers next to each other, equally wide. Only one thing on a screen is
/// the green one, so [strong] is for the week's suggestion.
class AnswerButtons extends StatelessWidget {
  const AnswerButtons({
    super.key,
    required this.no,
    required this.yes,
    required this.onNo,
    required this.onYes,
    this.strong = false,
    this.noColor,
  });

  final String no;
  final String yes;
  final VoidCallback onNo;
  final VoidCallback onYes;
  final bool strong;

  /// Of the first button, on a coloured card.
  final Color? noColor;

  static const double height = 44;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: NewDefaultButton.secondary(
          height: height,
          color: noColor,
          label: no,
          onPressed: onNo,
        ),
      ),
      Expanded(
        child:
            strong
                ? NewDefaultButton.primary(
                  height: height,
                  label: yes,
                  onPressed: onYes,
                )
                : NewDefaultButton.secondary(
                  height: height,
                  label: yes,
                  onPressed: onYes,
                ),
      ),
    ],
  );
}
