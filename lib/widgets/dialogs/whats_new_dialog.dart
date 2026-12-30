import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/whats_new/plus_badge.dart';
import 'package:habitt/widgets/whats_new/whats_new_dots.dart';
import 'package:habitt/widgets/whats_new/whats_new_optional_graphic.dart';
import 'package:habitt/widgets/whats_new/whats_new_plus_graphic.dart';
import 'package:habitt/widgets/whats_new/whats_new_scene.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// One-time popup with the news of 2.8.0, shown by `maybeShowWhatsNew`: days a
/// habit is optional on, then Habitt Plus. Closes with true when Insights
/// should open.
class WhatsNewDialog extends StatefulWidget {
  const WhatsNewDialog({
    super.key,
    required this.variant,
    this.syncFreeUntil,
    this.canSeeInsights = true,
  });

  final WhatsNewVariant variant;

  /// With [WhatsNewVariant.offerSyncing]. Null while it isn't known.
  final DateTime? syncFreeUntil;
  final bool canSeeInsights;

  @override
  State<WhatsNewDialog> createState() => _WhatsNewDialogState();
}

class _WhatsNewDialogState extends State<WhatsNewDialog> {
  static const int _count = 2;

  /// The dialog's own side padding.
  static const double _pageInset = 16;
  static const Duration _pageDuration = Duration(milliseconds: 350);

  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_index + 1);
      return;
    }
    _controller.animateToPage(
      _index + 1,
      duration: _pageDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final last = _index == _count - 1;
    final insights = last && widget.canSeeInsights;

    return NewDefaultDialog(
      title: loc.whatsNewHeading,
      showSecondaryButton: insights,
      secondaryButtonLabel: loc.gotIt,
      primaryButtonLabel:
          insights
              ? loc.whatsNewSeeInsights
              : last
              ? loc.gotIt
              : loc.next,
      onPrimaryButtonPressed:
          last ? () => Navigator.pop(context, insights) : _next,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          // ─── Pictures ─────────────────────────────────────
          LayoutBuilder(
            builder:
                (context, constraints) => SizedBox(
                  height: WhatsNewScene.heightFor(constraints.maxWidth),
                  // Pages reach the card's edges, so there is a gap between
                  // the pictures while swiping.
                  child: OverflowBox(
                    maxWidth: constraints.maxWidth + 2 * _pageInset,
                    child: PageView(
                      controller: _controller,
                      onPageChanged: (i) => setState(() => _index = i),
                      children: const [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: _pageInset),
                          child: WhatsNewOptionalGraphic(),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: _pageInset),
                          child: WhatsNewPlusGraphic(),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
          // ─── Text ─────────────────────────────────────────
          AnimatedSize(
            duration: _pageDuration,
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: _pageDuration,
              layoutBuilder:
                  (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, if (current != null) current],
                  ),
              child: KeyedSubtree(
                key: ValueKey((_index, widget.variant)),
                child: _text(loc),
              ),
            ),
          ),
          WhatsNewDots(index: _index, count: _count),
        ],
      ),
    );
  }

  Widget _text(AppLocalizations loc) {
    final cp = context.watch<ColorProvider>();
    final thanks = widget.variant == WhatsNewVariant.thanks;
    final titleStyle = TextStyle(
      color: cp.text,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (_index == 0)
          Text(loc.whatsNewOptionalTitle, style: titleStyle)
        else
          _plusTitle(
            thanks ? loc.whatsNewPlusYoursTitle : loc.whatsNewPlusTitle,
            titleStyle.copyWith(fontSize: 22),
          ),
        Text(
          _index == 0 ? loc.whatsNewOptionalDesc : _plusDesc(loc),
          style: TextStyle(color: cp.greyText, fontSize: 16, height: 1.35),
        ),
      ],
    );
  }

  /// [title] with the badge where the language puts the name.
  Widget _plusTitle(String Function(String plus) title, TextStyle style) {
    const slot = '\u{FFFC}';
    final parts = title(slot).split(slot);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: parts.first),
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: PlusBadge(),
          ),
          TextSpan(text: parts.last),
        ],
      ),
      semanticsLabel: title(PlusBadge.label),
      style: style,
    );
  }

  String _plusDesc(AppLocalizations loc) => switch (widget.variant) {
    WhatsNewVariant.thanks => loc.whatsNewPlusYoursDesc,
    WhatsNewVariant.offer => loc.whatsNewPlusDesc,
    WhatsNewVariant.offerSyncing => switch (widget.syncFreeUntil) {
      final date? => loc.whatsNewPlusSyncUntilDesc(
        DateFormat.yMMMd(loc.localeName).format(date),
      ),
      null => loc.whatsNewPlusSyncNowDesc,
    },
  };
}
