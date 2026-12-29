import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/schedule_type.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/widgets/default/new_default_switch.dart';
import 'package:habitt/widgets/default/selectable_weekdays.dart';
import 'package:habitt/widgets/habit_details/new/editable/select_habit_optional.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/habit_factory.dart';

late StateProvider _sp;

Future<void> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
}) async {
  SharedPreferences.setMockInitialValues({
    'color_mode': ColorMode.light.toString(),
  });
  final prefs = await SharedPreferences.getInstance();
  final cp = ColorProvider(prefs);
  _sp = StateProvider(prefs);
  addTearDown(cp.dispose);
  await tester.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<ColorProvider>.value(value: cp),
        ChangeNotifierProvider<StateProvider>.value(value: _sp),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Satoshi'),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SelectHabitOptional(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Satoshi')
      ..addFont(rootBundle.load('assets/new-fonts/Satoshi-Medium.otf'));
    await loader.load();
  });

  testWidgets('picks days, and only planned ones are saved', (tester) async {
    await _pump(tester);
    expect(find.byType(SelectableWeekdays), findsNothing);
    expect(
      find.text("It counts towards your perfect days whenever it's planned."),
      findsOneWidget,
    );

    await tester.tap(find.text('Some days'));
    await tester.pumpAndSettle();
    expect(find.text("Pick the days it's optional on."), findsOneWidget);
    await tester.tap(find.text('Sat'));
    await tester.tap(find.text('Sun'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Doesn't count towards perfect days streak. A miss still counts for this habit's own streak.",
      ),
      findsOneWidget,
    );
    expect(_sp.resolvedOptional.days, [6, 7]);

    // Monday to Saturday: Sunday can't be picked and isn't saved
    _sp.selectedScheduleOption = ScheduleType.weekly;
    for (var d = 1; d <= 6; d++) {
      _sp.toggleWeeklyDay(d);
    }
    await tester.pumpAndSettle();
    expect(_sp.resolvedOptional.days, [6]);
    await tester.tap(find.text('Sun'));
    expect(_sp.optionalDays, {6, 7});

    // planned again, still picked
    _sp.selectedScheduleOption = ScheduleType.daily;
    expect(_sp.resolvedOptional.days, [6, 7]);
  });

  testWidgets('every day', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Every day'));
    await tester.pumpAndSettle();
    expect(_sp.resolvedOptional.optional, isTrue);
    expect(find.byType(SelectableWeekdays), findsNothing);
  });

  testWidgets('a switch without fixed weekdays', (tester) async {
    await _pump(tester);
    _sp.setOptionalFromHabit(buildTestHabit(optionalDays: [6]));
    _sp.selectedScheduleOption = ScheduleType.monthly;
    await tester.pumpAndSettle();
    expect(find.text('Never'), findsNothing);
    expect(
      tester.widget<NewDefaultSwitch>(find.byType(NewDefaultSwitch)).value,
      isFalse,
    );
    expect(_sp.resolvedOptional.days, isEmpty);
    await tester.tap(find.byType(NewDefaultSwitch));
    await tester.pumpAndSettle();
    expect(_sp.resolvedOptional.optional, isTrue);
  });

  testWidgets('labels fit on one line in every language', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(tester, locale: locale);
      final loc = lookupAppLocalizations(locale);
      for (final label in [loc.never, loc.optionalSome, loc.optionalEvery]) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.size.height, lessThan(28), reason: '$locale $label');
      }
      expect(tester.takeException(), isNull);
    }
  });
}
