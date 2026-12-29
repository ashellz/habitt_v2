import 'dart:io';

import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/deleted_habits_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/category_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/util/optional_habit_order.dart';
import 'package:habitt/util/show_new_habit_creation_flow.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/default/new_circle_button.dart';
import 'package:habitt/widgets/default/optional_habits_section.dart';
import 'package:habitt/widgets/default/reorderable_grid.dart';
import 'package:habitt/widgets/habit_widget/habit_card.dart';
import 'package:habitt/widgets/main_page/categories/new_categories_list.dart';
import 'package:habitt/widgets/main_page/habits/demo_habits_grid.dart';
import 'package:habitt/widgets/main_page/habits/empty_habits_widget.dart';
import 'package:provider/provider.dart';

class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key});

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  bool _isScheduledTodayOn = false;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: ListView(
          children: [
            const SizedBox(height: 20),
            topSection(context, cp),
            NewCategoriesList(
              padding: null,
              standardColor: true,
              showAll: !_isScheduledTodayOn,
            ),
            scheduledTodayToggle(cp),
            if (context.watch<PreferencesProvider>().showDemoHabits)
              const DemoHabitsGrid(),
            ReorderingHabits(todaysOnly: _isScheduledTodayOn),
            if (Platform.isAndroid) SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Container scheduledTodayToggle(ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 16),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cp.border, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            loc.isScheduledToday,
            style: TextStyle(
              color: cp.text,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          NewDefaultSwitch(
            value: _isScheduledTodayOn,
            onChanged: (value) {
              setState(() {
                _isScheduledTodayOn = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Padding topSection(BuildContext context, ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0, left: 16.0, right: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            loc.allHabits,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cp.text,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              NewDefaultButton.secondarySmall(
                width: null,
                prefix: SvgPicture.asset(
                  "assets/images/new-svg/trash.svg",
                  colorFilter: ColorFilter.mode(
                    cp.isDark ? cp.lightGreyText : cp.greyText,
                    BlendMode.srcIn,
                  ),
                  width: 16,
                  height: 16,
                ),
                color: cp.bg,
                textColor: cp.isDark ? cp.lightGreyText : cp.greyText,
                onPressed:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DeletedHabitsPage(),
                      ),
                    ),
                borderColor: cp.border,
                child: Transform.translate(
                  offset: const Offset(0, -2),
                  child: Text(
                    loc.deleted,
                    style: TextStyle(
                      color: cp.isDark ? cp.lightGreyText : cp.greyText,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              NewCircleButton(
                svgPath: "assets/images/new-svg/plus.svg",
                cnIcon: CNSymbol("plus", size: 16, color: cp.bg),
                width: 36,
                height: 36,
                textColor: cp.bg,
                padding: EdgeInsets.all(10),
                color: cp.main,
                onPressed: () => showNewHabitCreationFlow(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ReorderingHabits extends StatefulWidget {
  const ReorderingHabits({super.key, required this.todaysOnly});

  final bool todaysOnly;

  @override
  State<ReorderingHabits> createState() => _ReorderingHabitsState();
}

class _ReorderingHabitsState extends State<ReorderingHabits> {
  // habit card when lifted: an opaque card that casts a shadow as it rises
  ReorderableGridLiftBuilder _liftDecoration(ColorProvider cp) {
    return (context, child, lift) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: cp.bg,
          borderRadius: BorderRadius.circular(24),
          boxShadow:
              lift > 0
                  ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: (cp.isDark ? 0.5 : 0.16) * lift,
                      ),
                      blurRadius: 24 * lift,
                      offset: Offset(0, 8 * lift),
                    ),
                  ]
                  : null,
        ),
        child: child,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    final hp = context.watch<HabitProvider>();
    final cp = context.watch<ColorProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final separateOptional =
        context.watch<PreferencesProvider>().separateOptionalHabits;

    // all habits: one optional on some days only stays in its category
    final today = DateTime.now();
    bool isOptional(Habit habit) =>
        widget.todaysOnly ? habit.isOptionalOn(today) : habit.optional;

    final scopedHabits =
        widget.todaysOnly
            ? hp.todaysHabits
            : hp.habits.where((habit) => habit.isDeleted != true).toList();
    final selectedCategoryId = categoryProvider.selectedCategoryId;
    final categories = categoryProvider.categories;
    final showCategoryTitles = selectedCategoryId == 0;

    final visibleCategories =
        categories.where((category) {
          if (selectedCategoryId != 0 && category.id != selectedCategoryId) {
            return false;
          }
          return scopedHabits.any(
            (habit) =>
                habit.categoryId == category.id &&
                !(separateOptional && isOptional(habit)),
          );
        }).toList();

    final optionalHabits = sortOptionalHabits(
      scopedHabits.where(
        (habit) =>
            separateOptional &&
            isOptional(habit) &&
            (selectedCategoryId == 0 || habit.categoryId == selectedCategoryId),
      ),
      categories,
    );

    if (visibleCategories.isEmpty && optionalHabits.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.55,
          child: EmptyHabitsWidget(),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (
            int sectionIndex = 0;
            sectionIndex < visibleCategories.length;
            sectionIndex++
          ) ...[
            if (sectionIndex > 0) const SizedBox(height: 18),
            if (showCategoryTitles)
              Text(
                visibleCategories[sectionIndex].getLocalizedName(context),
                style: TextStyle(
                  color: cp.lightGreyText,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            if (showCategoryTitles) const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final categoryHabits =
                    scopedHabits
                        .where(
                          (habit) =>
                              habit.categoryId ==
                                  visibleCategories[sectionIndex].id &&
                              !(separateOptional && isOptional(habit)),
                        )
                        .toList()
                      ..sort((a, b) {
                        // same order as HabitProvider, so drag indices match
                        final aOrder = a.order <= 0 ? 1 << 30 : a.order;
                        final bOrder = b.order <= 0 ? 1 << 30 : b.order;
                        final orderCompare = aOrder.compareTo(bOrder);
                        if (orderCompare != 0) {
                          return orderCompare;
                        }
                        return a.id.compareTo(b.id);
                      });

                final cardSize = (constraints.maxWidth - 10) / 2;

                return ReorderableGrid(
                  itemSize: cardSize,
                  liftBuilder: _liftDecoration(cp),
                  onReorder: (oldIndex, newIndex) {
                    hp.reorderHabitsInCategory(
                      categoryId: visibleCategories[sectionIndex].id,
                      oldIndex: oldIndex,
                      newIndex: newIndex,
                      todaysOnly: widget.todaysOnly,
                      separateOptional: separateOptional,
                    );
                  },
                  children: [
                    for (int index = 0; index < categoryHabits.length; index++)
                      HabitCard(
                        key: ValueKey(categoryHabits[index].id),
                        habit: categoryHabits[index],
                        cp: cp,
                        size: cardSize,
                      ),
                  ],
                );
              },
            ),
          ],
          // ─── Optional habits when separated ──────────────────────
          if (optionalHabits.isNotEmpty) ...[
            if (visibleCategories.isNotEmpty) const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final cardSize = (constraints.maxWidth - 10) / 2;

                return OptionalHabitsSection(
                  count: optionalHabits.length,
                  builder:
                      (context, _) => ReorderableGrid(
                        itemSize: cardSize,
                        liftBuilder: _liftDecoration(cp),
                        onReorder:
                            (oldIndex, newIndex) => hp.reorderOptionalHabits(
                              categories: categories,
                              visible: optionalHabits,
                              oldIndex: oldIndex,
                              newIndex: newIndex,
                            ),
                        children: [
                          for (final habit in optionalHabits)
                            HabitCard(
                              key: ValueKey(habit.id),
                              habit: habit,
                              cp: cp,
                              size: cardSize,
                            ),
                        ],
                      ),
                );
              },
            ),
          ],
          SizedBox(height: 50),
        ],
      ),
    );
  }
}
