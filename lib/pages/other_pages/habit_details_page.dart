import 'dart:async';
import 'dart:math';
import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/health_metric_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/habit_stats_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/util/amount_label_preset.dart';
import 'package:habitt/util/format_minutes_of_day.dart';
import 'package:habitt/util/get_duration_string.dart';
import 'package:habitt/util/goal_value_format.dart';
import 'package:habitt/util/get_sleep_amount_string.dart';
import 'package:habitt/util/resolve_amount_label_for_value.dart';
import 'package:habitt/util/show_delete_habit_flow.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/default_popup_menu.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habit_details/habit_primary_action_button.dart';
import 'package:habitt/widgets/habit_details/habit_schedule_info.dart';
import 'package:habitt/widgets/habit_details/health_stats/health_stats_card.dart';
import 'package:habitt/widgets/habit_details/habit_weekday_section.dart';
import 'package:habitt/widgets/habit_details/lighter_day_card.dart';
import 'package:habitt/widgets/habit_details/strength_over_time_section.dart';
import 'package:habitt/widgets/habit_details/strength_ring.dart';
import 'package:habitt/widgets/habit_details/new/habit_detail_stats_sections.dart';
import 'package:habitt/widgets/insights/connections_section.dart';
import 'package:habitt/widgets/stats/consistency_calendar.dart';
import 'package:habitt/widgets/habit_widget/new_habit_icon.dart';
import 'package:habitt/providers/language_provider.dart';
import 'package:habitt/widgets/sheets/habit_sheet.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

class HabitDetailsPage extends StatefulWidget {
  const HabitDetailsPage({super.key, required this.habitId});

  final int habitId;

  @override
  State<HabitDetailsPage> createState() => _HabitDetailsPageState();
}

class _HabitDetailsPageState extends State<HabitDetailsPage>
    with TickerProviderStateMixin {
  late final TextEditingController _notesController;
  late final FocusNode _notesFocusNode;
  late final StatusOverlayPopupController _statusOverlay;
  HabitProvider? _habitProvider;

  Timer? _notesDebounce;
  String? _pendingNotes;
  bool _isApplyingExternalNotes = false;

  @override
  void initState() {
    super.initState();
    _statusOverlay = StatusOverlayPopupController(vsync: this);
    _notesController = TextEditingController();
    _notesFocusNode = FocusNode();
    _notesController.addListener(_onNotesChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sp = context.read<StateProvider>();
      final habitProvider = context.read<HabitProvider>();
      if (sp.shouldUpdateStreaks) {
        habitProvider.assignStreaks(widget.habitId);
      } else {
        final habit = _findHabit(habitProvider);
        if (habit != null && habit.longestStreak < habit.streak) {
          habitProvider.assignStreaks(widget.habitId);
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _habitProvider ??= context.read<HabitProvider>();
  }

  @override
  void dispose() {
    _statusOverlay.dispose();
    _notesDebounce?.cancel();
    _persistNotesIfNeeded(allowWhenUnmounted: true);

    _notesController.removeListener(_onNotesChanged);
    _notesController.dispose();
    _notesFocusNode.dispose();
    super.dispose();
  }

  void _onNotesChanged() {
    if (_isApplyingExternalNotes) {
      return;
    }

    // Keep a copy of the latest text so we can persist it immediately
    // for example on dispose without relying on the debounce timer.
    _pendingNotes = _notesController.text;

    _notesDebounce?.cancel();
    _notesDebounce = Timer(const Duration(milliseconds: 500), () {
      _persistNotesIfNeeded();
    });
  }

  void _persistNotesIfNeeded({bool allowWhenUnmounted = false}) {
    if (!allowWhenUnmounted && !mounted) {
      return;
    }

    final habitProvider = _habitProvider;
    if (habitProvider == null) {
      return;
    }

    final habit = _findHabit(habitProvider);
    if (habit == null) {
      return;
    }

    // Prefer the pending notes buffer if present — this captures the
    // very latest edit even if the debounce timer didn't fire yet.
    final newNotes = _pendingNotes ?? _notesController.text;
    _pendingNotes = null;
    if (newNotes == habit.description) {
      return;
    }

    final updated = habit.copy()..description = newNotes;
    habitProvider.updateHabit(updated);
  }

  Habit? _findHabit(HabitProvider provider) {
    for (final habit in provider.habits) {
      if (habit.id == widget.habitId) {
        return habit;
      }
    }
    return null;
  }

  bool _isToday(DateTime date) {
    final today = DateTime.now();
    return date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
  }

  // Returns the habit snapshot for the given date (completion state, progress).
  // Falls back to the live habit if the date is today or the snapshot is missing.
  Habit? _findHabitForDate(HabitProvider provider, DateTime date) {
    if (_isToday(date)) return _findHabit(provider);
    final dayHabits = provider.getHabitsFromDay(date);
    for (final h in dayHabits) {
      if (h.id == widget.habitId) return h;
    }
    return _findHabit(provider);
  }

  void _syncNotesFromHabit(Habit habit) {
    if (_notesFocusNode.hasFocus) {
      return;
    }

    final text = habit.description;
    if (_notesController.text == text) {
      return;
    }

    _isApplyingExternalNotes = true;
    _notesController.text = text;
    _notesController.selection = TextSelection.collapsed(offset: text.length);
    _isApplyingExternalNotes = false;
  }

  Future<void> _openEditSheet(Habit habit) async {
    final cp = context.read<ColorProvider>();

    await showModalBottomSheet(
      context: context,
      backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
      barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
      isScrollControlled: true,
      builder: (context) => HabitSheet(habit: habit),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final habitProvider = context.watch<HabitProvider>();
    final habit = _findHabit(habitProvider);
    final loc = AppLocalizations.of(context)!;

    if (habit == null) {
      return Scaffold(
        backgroundColor: cp.habitBg,
        body: Center(
          child: Text(
            loc.habitNotFound,
            style: TextStyle(
              color: cp.text,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    _syncNotesFromHabit(habit);

    final selectedDate = habitProvider.selectedDate;
    final effectiveDate = selectedDate ?? DateTime.now();
    final displayHabit =
        _findHabitForDate(habitProvider, effectiveDate) ?? habit;

    final stats = context.watch<HabitStatsProvider>().statsForHabit(
      habit,
      locale: Localizations.localeOf(context),
    );

    final isCompletedToday = _isToday(effectiveDate) && displayHabit.completed;
    final effectiveStreak =
        stats.currentStreak +
        (isCompletedToday && stats.currentStreak > 0 ? 1 : 0);
    final effectiveLongest = max(effectiveStreak, stats.longestStreak);

    return Scaffold(
      backgroundColor: cp.habitBg,
      body: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: RefreshIndicator(
          color: cp.main,
          onRefresh:
              () => context.read<HabitProvider>().recalculateHabitStreaks(
                widget.habitId,
              ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              0,
              MediaQuery.of(context).padding.top,
              0,
              0,
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Container(
                color: cp.habitBg,
                child: Column(
                  children: [
                    _topBar(cp, habit),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          const SizedBox(height: 14),
                          _summaryCard(cp, habit, displayHabit, stats),
                          if (_isToday(effectiveDate))
                            LighterDayCard(habitId: habit.id),

                          const SizedBox(height: 18),
                          _notesSection(cp),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                color: cp.bg,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    SizedBox(height: 24),
                    HabitScheduleInfo(habit: habit, cp: cp),
                    SizedBox(height: 12),
                    if (habit.healthMetric != null) ...[
                      HealthStatsCard(habit: habit),
                      SizedBox(height: 24),
                    ],
                    HabitDetailStatsSections(
                      habit: habit,
                      stats: stats,
                      currentStreakOverride: effectiveStreak,
                      longestStreakOverride: effectiveLongest,
                    ),
                    HabitWeekdaySection(habitId: habit.id),
                    ConnectionsSection(habitId: habit.id),
                    SizedBox(height: 28),
                    StrengthOverTimeSection(stats: stats),
                    SizedBox(height: 24),
                    ConsistencyCalendar(habitStats: stats),
                    SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 24,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pauseHabit(Habit habit) async {
    final loc = AppLocalizations.of(context)!;
    final confirmed = await showDialogSheet(
      context: context,
      builder:
          (dialogContext) => NewDefaultDialog(
            title: loc.pauseHabitName(
              habit.resolvedName(
                context.read<LanguageProvider>().locale?.languageCode ??
                    Localizations.localeOf(context).languageCode,
              ),
            ),
            desc: loc.pauseHabitDesc,
            primaryButtonLabel: loc.pauseHabit,
            onPrimaryButtonPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
          ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<HabitProvider>().pauseHabit(habit);
    if (!mounted) return;
    final cp = context.read<ColorProvider>();
    _statusOverlay.show(
      context: context,
      cp: cp,
      title: loc.habitPaused,
      isError: false,
      iconPath: 'assets/images/new-svg/pause.svg',
      iconColor: cp.text,
    );
  }

  void _unpauseHabit(Habit habit) {
    final loc = AppLocalizations.of(context)!;
    context.read<HabitProvider>().unpauseHabit(habit);
    if (!mounted) return;
    final cp = context.read<ColorProvider>();
    _statusOverlay.show(
      context: context,
      cp: cp,
      title: loc.habitUnpaused,
      isError: false,
      iconWidget: Icon(Icons.play_arrow_rounded, size: 24, color: cp.main),
    );
  }

  Future<void> _restoreHabit(Habit habit) async {
    final loc = AppLocalizations.of(context)!;
    final confirmed = await showDialogSheet(
      context: context,
      builder:
          (dialogContext) => NewDefaultDialog(
            title: loc.habitDeleted,
            desc: loc.restoreDeletedHabitConfirm,
            primaryButtonLabel: loc.restore,
            onPrimaryButtonPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
          ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<HabitProvider>().restoreHabit(habit);
    if (!mounted) return;
    final cp = context.read<ColorProvider>();
    _statusOverlay.show(
      context: context,
      cp: cp,
      title: loc.habitRestored,
      isError: false,
    );
  }

  Widget _topBar(ColorProvider cp, Habit habit) {
    final loc = AppLocalizations.of(context)!;

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
            child: Container(
              padding: const EdgeInsets.only(left: 16),
              color: Colors.transparent,
              height: 36,
              width: 60,
              child: Align(
                alignment: Alignment.centerLeft,
                child: SvgPicture.asset(
                  "assets/images/new-svg/back.svg",
                  colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                loc.habitDetails,
                style: TextStyle(
                  color: cp.text,
                  fontSize: 34 / 1.8,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child:
                habit.isDeleted == true
                    ? NewCircleButton(
                      onPressed: () => _restoreHabit(habit),
                      svgPath: 'assets/images/new-svg/restore.svg',
                      cnIcon: CNSymbol('arrow.uturn.backward', size: 16),
                      width: 44,
                      height: 44,
                      color: cp.bg,
                      padding: const EdgeInsets.all(13),
                    )
                    : DefaultPopupMenu(
                      buttonIcon: CNSymbol('ellipsis', size: 14),
                      items: [
                        DefaultPopupMenuItem(
                          label: loc.editHabit,
                          svgPath: 'assets/images/new-svg/edit.svg',
                          cnIcon: CNSymbol('pencil', size: 16),
                          onTap: () => _openEditSheet(habit),
                        ),
                        DefaultPopupMenuItem(
                          label:
                              habit.isPaused == true
                                  ? loc.unpauseHabit
                                  : loc.pauseHabit,
                          icon:
                              habit.isPaused == true
                                  ? Icon(Icons.play_arrow_rounded, size: 18)
                                  : null,
                          cnIcon:
                              habit.isPaused == true
                                  ? CNSymbol('play.fill', size: 16)
                                  : CNSymbol('pause.fill', size: 16),
                          svgPath: 'assets/images/new-svg/pause.svg',
                          onTap:
                              () =>
                                  habit.isPaused == true
                                      ? _unpauseHabit(habit)
                                      : _pauseHabit(habit),
                        ),
                        DefaultPopupMenuItem(
                          isDestructive: true,
                          label: loc.deleteHabit,
                          svgPath: 'assets/images/new-svg/trash.svg',
                          cnIcon: CNSymbol('trash', size: 16),
                          color: cp.error,
                          onTap: () => showDeleteHabitFlow(habit, context),
                        ),
                      ],
                      child: NewCircleButton(
                        onPressed: () {},
                        svgPath: 'assets/images/new-svg/more.svg',
                        cnIcon: CNSymbol('ellipsis', size: 14),
                        width: 44,
                        height: 44,
                        color: cp.bg,
                        padding: const EdgeInsets.all(13),
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(
    ColorProvider cp,
    Habit habit,
    Habit displayHabit,
    HabitStatsData stats,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: cp.isDark ? cp.field : cp.bg,
        shape: RoundedRectangleBorder(
          side: BorderSide(width: 1, color: cp.border),
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 16,
                  children: [
                    NewHabitIcon(
                      forceColor: cp.border,
                      iconPath: habit.iconPath,
                      isCompleted: displayHabit.completed,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              habit.resolvedName(
                                context
                                        .read<LanguageProvider>()
                                        .locale
                                        ?.languageCode ??
                                    Localizations.localeOf(
                                      context,
                                    ).languageCode,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cp.text,
                                fontSize: 19 / 1.2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _summaryMeta(cp, displayHabit),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                HabitPrimaryActionButton(habit: displayHabit),
              ],
            ),
          ),
          StrengthRing(strength: stats.currentStrength),
        ],
      ),
    );
  }

  Widget _summaryMeta(ColorProvider cp, Habit habit) {
    final hasAmount = habit.tracksAmount;
    final hasDuration = habit.tracksDuration;
    final hasTimeOfDay = habit.tracksTimeOfDay;

    if (hasAmount || hasDuration || hasTimeOfDay) {
      final row = Row(
        children: [
          hasAmount && habit.healthMetric != HealthMetricType.sleep
              ? Icon(Icons.repeat, size: 14, color: cp.lightGreyText)
              : SvgPicture.asset(
                'assets/images/new-svg/clock.svg',
                width: 14,
                height: 14,
              ),
          const SizedBox(width: 6),
          Text(
            hasAmount
                ? _amountLine(habit)
                : hasTimeOfDay
                ? _timeOfDayLine(habit)
                : _durationLine(habit),
            style: TextStyle(color: cp.lightGreyText, fontSize: 13),
          ),
        ],
      );
      if (!habit.hasDayGoal) return row;
      final loc = AppLocalizations.of(context)!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          row,
          Text(
            loc.lighterDayUsualGoalNote(
              formatGoalValue(
                habit,
                hasDuration ? habit.duration : habit.amount,
                loc,
                customSingulars: context.read<StateProvider>().customSingulars,
              ),
            ),
            style: TextStyle(color: cp.main, fontSize: 13),
          ),
        ],
      );
    }

    return SizedBox.shrink();
  }

  // bedtime / wake time: the logged time once there is one, otherwise the target
  String _timeOfDayLine(Habit habit) {
    return formatMinutesOfDay(
      context,
      habit.amountCompleted > 0 ? habit.amountCompleted : habit.amount,
    );
  }

  String _amountLine(Habit habit) {
    // sleep amounts are minutes, shown as a duration instead of a count
    if (habit.healthMetric == HealthMetricType.sleep) {
      return getSleepAmountString(habit);
    }
    final baseLabel =
        habit.amountLabel.trim().isEmpty
            ? AmountLabelPreset.times.plural
            : habit.amountLabel;
    final loc = AppLocalizations.of(context)!;
    final customSingulars = context.read<StateProvider>().customSingulars;
    final label = resolveAmountLabelForValue(
      baseLabel,
      habit.completed ? habit.amountCompleted : habit.effectiveAmount,
      loc,
      customSingulars: customSingulars,
    );
    if (habit.completed) {
      return '${habit.amountCompleted} $label';
    }
    if (habit.amountCompleted > 0) {
      return '${habit.amountCompleted} / ${habit.effectiveAmount} $label';
    }
    return '${habit.effectiveAmount} $label';
  }

  String _durationLine(Habit habit) {
    final liveDurationSeconds = context.select<TimerProvider, int?>(
      (t) => t.liveProgressFor(habit.id),
    );

    final int durationCompletedValue =
        liveDurationSeconds ?? habit.durationCompleted;
    final hasProgress = durationCompletedValue > 0;
    final isCompleted = habit.completed;

    if ((hasProgress && !isCompleted) &&
        durationCompletedValue < habit.effectiveDuration) {
      return "${getDurationString(durationCompletedValue)} / ${getDurationString(habit.effectiveDuration)}";
    } else if (isCompleted ||
        durationCompletedValue >= habit.effectiveDuration) {
      return getDurationString(durationCompletedValue);
    }
    return getDurationString(habit.effectiveDuration);
  }

  Widget _notesSection(ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;

    return NewDefaultTextField(
      title: loc.notes,
      color: cp.isDark ? cp.field : cp.bg,
      titleFontSize: 16,
      focusNode: _notesFocusNode,
      controller: _notesController,
      minLines: 3,
      maxLines: 5,
    );
  }
}
