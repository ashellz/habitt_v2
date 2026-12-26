import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/onboarding/onboarding_scaffold.dart';
import 'package:provider/provider.dart';

/// What to greet the user with. Only kept on the device.
class NameStep extends StatefulWidget {
  const NameStep({super.key, required this.onDone});

  /// Null when skipped.
  final ValueChanged<String?> onDone;

  @override
  State<NameStep> createState() => _NameStepState();
}

class _NameStepState extends State<NameStep> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) widget.onDone(name);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return OnboardingScaffold(
      progress: 1,
      onBack: null,
      title: loc.onboardingNameTitle,
      subtitle: loc.onboardingNameSubtitle,
      primaryLabel: loc.next,
      onPrimary: _name.text.trim().isEmpty ? null : _submit,
      secondaryLabel: loc.skip,
      onSecondary: () => widget.onDone(null),
      children: [
        NewDefaultTextField(
          controller: _name,
          hint: loc.yourName,
          showBorder: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          maxTextLength: 30,
          counterText: '',
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.givenName],
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: cp.greyText),
              Expanded(
                child: Text(
                  loc.onboardingNamePrivacy,
                  style: TextStyle(
                    color: cp.greyText,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
