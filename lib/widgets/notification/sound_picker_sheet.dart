import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/notification_sound_waveforms.dart';
import 'package:habitt/services/notification_sounds.dart';
import 'package:habitt/services/sound_preview_player.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/fixed_top_sheet_body.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/notification/sound_pad.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

String notificationSoundDisplayName(AppLocalizations loc, String key) {
  if (key == NotificationSounds.defaultKey) {
    return loc.notificationSoundAppDefault;
  }
  if (key == NotificationSounds.systemKey) {
    return loc.notificationSoundSystemDefault;
  }
  // Numbered by POSITION in the list (not by filename), so the numbering stays
  // contiguous regardless of which file is the App Default.
  final number = NotificationSounds.numberFor(key);
  if (number != null) return loc.soundNumbered(number);
  return key;
}

Future<void> showSoundPickerSheet({
  required BuildContext context,
  required String selectedKey,
  required ValueChanged<String> onSelected,
  bool allowInherit = false,
}) {
  final cp = context.read<ColorProvider>();
  final maxSheetHeight = MediaQuery.of(context).size.height - 59 - 16;

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
    barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
    isScrollControlled: true,
    builder:
        (_) => _SoundPickerSheet(
          selectedKey: selectedKey,
          allowInherit: allowInherit,
          onSelected: onSelected,
          maxSheetHeight: maxSheetHeight,
        ),
  );
}

class _SoundPickerSheet extends StatefulWidget {
  const _SoundPickerSheet({
    required this.selectedKey,
    required this.allowInherit,
    required this.onSelected,
    required this.maxSheetHeight,
  });

  final String selectedKey;
  final bool allowInherit;
  final ValueChanged<String> onSelected;
  final double maxSheetHeight;

  @override
  State<_SoundPickerSheet> createState() => _SoundPickerSheetState();
}

class _SoundPickerSheetState extends State<_SoundPickerSheet>
    with SingleTickerProviderStateMixin {
  late String _selected = widget.selectedKey;

  // how far the preview of the selected sound has played
  late final AnimationController _playback = AnimationController(vsync: this);

  @override
  void dispose() {
    // stops playing sounds on sheet close
    SoundPreviewPlayer.instance.stop();
    _playback.dispose();
    super.dispose();
  }

  /// The numbered sounds need Plus, except the one that was in use already.
  bool _isLocked(String key) =>
      BillingService.plusLocked &&
      NotificationSounds.numberFor(key) != null &&
      key != widget.selectedKey;

  Future<void> _onPick(String key) async {
    if (_isLocked(key)) {
      SoundPreviewPlayer.instance.stop();
      if (!await openPaywall(context, PaywallReason.sounds) || !mounted) return;
    }
    setState(() => _selected = key);
    widget.onSelected(key);
    if (NotificationSounds.isPreviewable(key)) {
      SoundPreviewPlayer.instance.preview(key);
      final waveform = SoundWaveform.byKey[key];
      if (waveform != null) {
        _playback.duration = waveform.duration;
        _playback.forward(from: 0);
      }
    } else {
      _playback.reset();
      // system default and habit global default have no preview
      SoundPreviewPlayer.instance.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    // the choices that aren't one of the numbered sounds get the wide pads
    final defaults = [
      if (widget.allowInherit) NotificationSounds.inheritKey,
      NotificationSounds.defaultKey,
      NotificationSounds.systemKey,
    ];
    final numbered = NotificationSounds.numberedKeys;
    String label(String key) =>
        key == NotificationSounds.inheritKey
            ? loc.useGlobalDefaultSound
            : notificationSoundDisplayName(loc, key);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.maxSheetHeight),
      child: FixedTopSheetBody(
        topBar: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _topSection(context, cp, loc),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              // "use global default" takes a row of its own
              if (widget.allowInherit)
                _pad(defaults.first, label(defaults.first), wide: true),
              _padRow([
                for (final key in defaults.skip(widget.allowInherit ? 1 : 0))
                  _pad(key, label(key), wide: true),
              ], columns: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Text(
                  loc.soundPickerMore,
                  style: TextStyle(color: cp.lightGreyText, fontSize: 14),
                ),
              ),
              for (var i = 0; i < numbered.length; i += 3)
                _padRow([
                  for (final key in numbered.skip(i).take(3))
                    _pad(key, label(key)),
                ], columns: 3),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Text(
                  loc.soundPickerHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cp.lightGreyText, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pad(String key, String label, {bool wide = false}) {
    return SoundPad(
      label: label,
      waveform: SoundWaveform.byKey[key],
      isSelected: key == _selected,
      playback: _playback,
      isWide: wide,
      isLocked: _isLocked(key),
      onTap: () => _onPick(key),
    );
  }

  // equal width columns, a short last row keeps the width of the others
  Widget _padRow(List<Widget> pads, {required int columns}) {
    return Row(
      spacing: 10,
      children: [
        for (var i = 0; i < columns; i++)
          Expanded(child: i < pads.length ? pads[i] : const SizedBox()),
      ],
    );
  }

  Widget _topSection(
    BuildContext context,
    ColorProvider cp,
    AppLocalizations loc,
  ) {
    void close() {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Stack(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: close,
                child: Container(
                  padding: const EdgeInsets.only(left: 16),
                  color: Colors.transparent,
                  height: 36,
                  width: 66 + 16,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SvgPicture.asset(
                      "assets/images/new-svg/back.svg",
                      colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
                    ),
                  ),
                ),
              ),
              NewDefaultButton.primarySmall(
                width: null,
                onPressed: close,
                label: loc.done,
              ),
            ],
          ),
          Center(
            child: Text(
              loc.notificationSoundSettingTitle,
              style: TextStyle(
                color: cp.text,
                fontSize: 22,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
