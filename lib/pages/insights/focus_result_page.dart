import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_focus.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/insights/connection_card.dart';
import 'package:habitt/widgets/insights/focus_days.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:provider/provider.dart';

Future<void> openFocusResult(BuildContext context, FocusResult result) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => FocusResultPage(result: result)));

/// What changed, without saying why.
String focusHeadline(AppLocalizations loc, FocusResult r, String name) {
  if (r.tooFewDays) return loc.focusFew;
  if (!r.comparable) return loc.focusNoCompare(name);
  return switch ((r.habitChange, r.othersChange)) {
    (FocusChange.up, FocusChange.up) => loc.focusBothUp(name),
    (FocusChange.up, FocusChange.same) => loc.focusHabitUp(name),
    (FocusChange.up, FocusChange.down) => loc.focusHabitUpRestDown(name),
    (FocusChange.same, FocusChange.up) => loc.focusRestUp(name),
    (FocusChange.same, FocusChange.same) => loc.focusSame,
    (FocusChange.same, FocusChange.down) => loc.focusRestDown(name),
    (FocusChange.down, _) => loc.focusHabitDown(name),
  };
}

/// How the two weeks of a focus went, against the 4 weeks before.
class FocusResultPage extends StatefulWidget {
  const FocusResultPage({super.key, required this.result});

  final FocusResult result;

  @override
  State<FocusResultPage> createState() => _FocusResultPageState();
}

class _FocusResultPageState extends State<FocusResultPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<InsightsProvider>().markResultSeen(widget.result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final text = InsightText(context, context.watch<InsightsProvider>());
    final r = widget.result;
    final n = r.numbers;
    final name = text.resultName(r);
    final better =
        r.comparable &&
        (r.habitChange == FocusChange.up || r.othersChange == FocusChange.up);
    final othersNow = n.othersNow, othersBefore = n.othersBefore;

    return InsightPage(
      title: loc.focusResultTitle,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            children: [
              InsightCircle.emoji(r.icon, size: 72),
              const SizedBox(height: 16),
              Text(
                focusHeadline(loc, r, name),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 22,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              if (r.tooFewDays || (r.comparable && !better)) ...[
                Text(
                  r.tooFewDays
                      ? loc.focusFewText(n.loggedDays)
                      : loc.focusSameText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: insightGrey(cp),
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              InsightCaption(text.days(r.start, r.end)),
            ],
          ),
        ),
        if (!r.tooFewDays)
          Column(
            spacing: 10,
            children: [
              _Change(
                label: name,
                before: switch (n.perWeekBefore) {
                  final b? when r.comparable => text.decimal(halves(b)),
                  _ => null,
                },
                now: text.decimal(halves(r.perWeekNow)),
                unit: loc.focusDaysAWeek(halves(r.perWeekNow)),
                up: r.comparable && r.habitChange == FocusChange.up,
              ),
              if (othersNow != null)
                _Change(
                  label: loc.focusEverythingElse,
                  before:
                      r.comparable && othersBefore != null
                          ? '${percentOf(othersBefore)}%'
                          : null,
                  now: '${percentOf(othersNow)}%',
                  unit: loc.focusCompleted,
                  up: r.comparable && r.othersChange == FocusChange.up,
                ),
            ],
          ),
        InsightSection(
          title: loc.focusYourDays,
          children: [
            FocusDays(n.days),
            InsightCaption(loc.focusDoneOn(n.done, n.planned)),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            NewDefaultButton.primary(
              label: better ? loc.focusGreat : loc.focusGotIt,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            if (r.comparable)
              InsightCaption(
                better ? loc.focusComparedOther : loc.focusCompared,
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ],
    );
  }
}

/// "4 → 6 days a week"
class _Change extends StatelessWidget {
  const _Change({
    required this.label,
    required this.before,
    required this.now,
    required this.unit,
    required this.up,
  });

  final String label;
  final String? before;
  final String now;
  final String unit;
  final bool up;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return InsightBox(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            InsightCaption(label),
            Semantics(
              // the arrow says nothing to a screen reader
              label: [
                '$now $unit',
                if (before != null) loc.focusBeforeValue(before!),
              ].join(', '),
              excludeSemantics: true,
              child: Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        spacing: 10,
                        children: [
                          if (before != null) ...[
                            Text(
                              before!,
                              style: TextStyle(
                                color: insightGrey(cp),
                                fontSize: 32,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            RotatedBox(
                              quarterTurns: 2,
                              child: SvgPicture.asset(
                                insightIcon('arrow-left'),
                                width: 20,
                                height: 20,
                                colorFilter: ColorFilter.mode(
                                  insightGrey(cp),
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),
                          ],
                          Text(
                            now,
                            style: TextStyle(
                              color: up ? cp.progressGreen : cp.text,
                              fontSize: 40,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(child: InsightCaption(unit)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
