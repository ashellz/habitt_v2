import 'package:flutter/material.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/widgets/insights/weekday_section.dart';
import 'package:provider/provider.dart';

/// The weekday, or weekend, on which this habit clearly fails, on its details
/// page. Part of Plus, and takes no room without a clear one.
class HabitWeekdaySection extends StatefulWidget {
  const HabitWeekdaySection({super.key, required this.habitId});

  final int habitId;

  @override
  State<HabitWeekdaySection> createState() => _HabitWeekdaySectionState();
}

class _HabitWeekdaySectionState extends State<HabitWeekdaySection> {
  late final InsightsProvider? _insights = context.read<InsightsProvider?>();
  late final DayOff? _offBefore;

  @override
  void initState() {
    super.initState();
    _offBefore = _insights?.dayOff;
  }

  @override
  void dispose() {
    _insights?.forgetDayOff(keep: _offBefore);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insights = context.watch<InsightsProvider?>();
    if (insights == null || !insights.visible || !insights.hasPlus) {
      return const SizedBox.shrink();
    }
    final pattern = insights.weekdayFor(widget.habitId);
    if (pattern == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: WeekdaySection(pattern: pattern, showHabit: false),
    );
  }
}
