import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/dialogs/whats_new_dialog.dart';
import 'package:habitt/widgets/whats_new/plus_badge.dart';
import 'package:habitt/widgets/whats_new/whats_new_optional_graphic.dart';
import 'package:habitt/widgets/whats_new/whats_new_plus_graphic.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/onboarding_harness.dart' show loadAppFonts;

Future<void> _pump(
  WidgetTester tester, {
  WhatsNewVariant variant = WhatsNewVariant.offer,
  DateTime? syncFreeUntil,
  bool canSeeInsights = true,
  bool dark = false,
  bool still = false,
  Locale locale = const Locale('en'),
  double width = 390,
  double textScale = 1,
}) async {
  SharedPreferences.setMockInitialValues({
    'color_mode': (dark ? ColorMode.dark : ColorMode.light).toString(),
  });
  final prefs = await SharedPreferences.getInstance();
  tester.view
    ..physicalSize = Size(width, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => ColorProvider(prefs),
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Satoshi'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: still,
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: WhatsNewDialog(
              variant: variant,
              syncFreeUntil: syncFreeUntil,
              canSeeInsights: canSeeInsights,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) async {
  final loc = AppLocalizations.of(tester.element(find.byType(PageView)))!;
  await tester.tap(find.text(loc.next));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('optional days first, then Habitt Plus', (tester) async {
    await _pump(tester);
    expect(find.text("What's new"), findsOneWidget);
    expect(find.text('Optional on the days you choose'), findsOneWidget);
    expect(find.byType(WhatsNewOptionalGraphic), findsOneWidget);
    expect(find.text('Got it'), findsNothing);

    await _next(tester);
    expect(find.bySemanticsLabel('Meet Habitt Plus'), findsOneWidget);
    expect(find.textContaining('Everything else stays free'), findsOneWidget);
    expect(find.byType(WhatsNewPlusGraphic), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
    expect(find.text('See Insights'), findsOneWidget);
  });

  testWidgets('can be swiped both ways', (tester) async {
    await _pump(tester);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('See Insights'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('swiping keeps a gap and the main button', (tester) async {
    await _pump(tester);
    Element button(String label) => tester.element(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(NewDefaultButton),
      ),
    );
    final main = button('Next');

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-180, 0));
    await tester.pump();
    expect(
      tester.getRect(find.byType(WhatsNewPlusGraphic)).left -
          tester.getRect(find.byType(WhatsNewOptionalGraphic)).right,
      closeTo(32, .5),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(button('See Insights'), same(main));
  });

  testWidgets('syncing without Plus: until when, or for now', (tester) async {
    await _pump(
      tester,
      variant: WhatsNewVariant.offerSyncing,
      syncFreeUntil: DateTime(2027, 1, 8),
    );
    await _next(tester);
    expect(
      find.textContaining('Your sync stays free until Jan 8, 2027.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, variant: WhatsNewVariant.offerSyncing);
    await _next(tester);
    expect(
      find.textContaining('Your sync stays free for now.'),
      findsOneWidget,
    );
  });

  testWidgets('with Plus it thanks', (tester) async {
    await _pump(tester, variant: WhatsNewVariant.thanks);
    await _next(tester);
    expect(find.bySemanticsLabel('Habitt Plus is yours'), findsOneWidget);
    expect(find.textContaining('Thank you for supporting'), findsOneWidget);
  });

  testWidgets('without Insights there is only Got it', (tester) async {
    await _pump(tester, canSeeInsights: false);
    await _next(tester);
    expect(find.text('Got it'), findsOneWidget);
    expect(find.text('See Insights'), findsNothing);
  });

  testWidgets('with reduced motion the pictures are finished at once', (
    tester,
  ) async {
    await _pump(tester, still: true);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump();
    final opacities = tester.widgetList<Opacity>(
      find.descendant(
        of: find.byType(WhatsNewPlusGraphic),
        matching: find.byType(Opacity),
      ),
    );
    expect(opacities, isNotEmpty);
    expect(opacities.every((o) => o.opacity == 1), isTrue);
  });

  test('white is easy to read on all of the badge', () {
    for (final (i, color) in PlusBadge.colors.indexed) {
      final next = PlusBadge.colors[(i + 1).clamp(0, 2)];
      for (final t in [0.0, .25, .5, .75]) {
        final c = Color.lerp(color, next, t)!;
        expect(1.05 / (c.computeLuminance() + .05), greaterThan(4.5));
      }
    }
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('fits on small phones and with large text: $locale', (
      tester,
    ) async {
      for (final (width, scale, dark) in [
        (320.0, 1.0, false),
        (320.0, 2.0, true),
        (390.0, 1.3, true),
        (800.0, 1.0, false),
      ]) {
        for (final variant in [WhatsNewVariant.offer, WhatsNewVariant.thanks]) {
          await _pump(
            tester,
            variant: variant,
            locale: locale,
            width: width,
            textScale: scale,
            dark: dark,
          );
          await _next(tester);
          expect(tester.takeException(), isNull);
          final badge = tester.getRect(find.byType(PlusBadge));
          expect(badge.right, lessThanOrEqualTo(width - 31));
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }
}
