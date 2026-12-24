import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/notification_sound_waveforms.dart';
import 'package:provider/provider.dart';

/// One sound in the sound picker: its waveform over its name. It owns no
/// selection or preview state, the sheet drives [isSelected], [playback] and
/// [onTap].
class SoundPad extends StatelessWidget {
  const SoundPad({
    super.key,
    required this.label,
    required this.waveform,
    required this.isSelected,
    required this.playback,
    required this.onTap,
    this.isWide = false,
    this.isLocked = false,
  });

  final String label;

  /// Null when there is nothing to hear (system default, global default),
  /// which draws a flat line.
  final SoundWaveform? waveform;
  final bool isSelected;

  /// Progress of the selected sound's preview.
  final Animation<double> playback;
  final VoidCallback onTap;
  final bool isWide;

  /// Needs Habitt Plus.
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Semantics(
      button: true,
      selected: isSelected,
      hint: isLocked ? AppLocalizations.of(context)!.plusNeeded : null,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          // a minimum, so large text grows the pad instead of overflowing
          constraints: BoxConstraints(minHeight: isWide ? 96 : 104),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected ? cp.mainTint : cp.field,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isSelected ? cp.main.withValues(alpha: 0.45) : cp.border,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              CustomPaint(
                size: Size(isWide ? 117 : 78, isWide ? 36 : 40),
                painter: _WaveformPainter(
                  bars: waveform?.bars,
                  count: isWide ? 20 : 16,
                  gap: isWide ? 3 : 2,
                  color: isSelected ? cp.main : cp.greyText,
                  unplayedColor: cp.main.withValues(alpha: 0.25),
                  playback: isSelected ? playback : null,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: [
                  if (isLocked)
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: cp.lightGreyText,
                    ),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cp.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Waveform ─────────────────────────────────────────────
class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.bars,
    required this.count,
    required this.gap,
    required this.color,
    required this.unplayedColor,
    required this.playback,
  }) : super(repaint: playback);

  final List<int>? bars;
  final int count;
  final double gap;
  final Color color;
  final Color unplayedColor;
  final Animation<double>? playback;

  static const double _barWidth = 3;
  static const double _minHeight = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final animation = playback;
    final isPlaying = animation != null && animation.isAnimating;
    final width = count * _barWidth + (count - 1) * gap;
    var x = (size.width - width) / 2;

    for (var i = 0; i < count; i++) {
      final level = bars == null ? 0 : bars![i * bars!.length ~/ count];
      final height = (level / 100 * size.height).clamp(_minHeight, size.height);
      final isPlayed = !isPlaying || i / count <= animation.value;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - height) / 2, _barWidth, height),
          const Radius.circular(2),
        ),
        Paint()..color = isPlayed ? color : unplayedColor,
      );
      x += _barWidth + gap;
    }
  }

  // while playing, the last frame is drawn when the animation ends, which
  // repaints through `repaint` too
  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.color != color ||
      old.unplayedColor != unplayedColor ||
      old.playback != playback ||
      old.bars != bars;
}
