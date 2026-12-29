import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/support_thanks.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_plus_store.dart';
import '../fixtures/onboarding_harness.dart';

Future<void> dismissWelcome(WidgetTester tester) async {
  await tester.tap(find.text('Got it'));
  // the confetti and the sheet both have to finish
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => donationSound = () async {});

  Future<void> open(
    WidgetTester tester,
    FakePlusStore store, {
    PaywallReason reason = PaywallReason.general,
    Locale locale = const Locale('en'),
    Size size = const Size(375, 812),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),
        ],
        child: MaterialApp(
          theme: ThemeData(fontFamily: 'Satoshi'),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
          home: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => PaywallPage(store: store, reason: reason),
                        ),
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder page() => find.byType(PaywallPage);

  testWidgets('yearly is selected and says what it costs after the trial', (
    tester,
  ) async {
    await open(tester, FakePlusStore());
    expect(find.text('Save 44%'), findsOneWidget);
    expect(find.text('7 days free'), findsOneWidget, reason: 'yearly only');
    expect(
      find.text('7 days free, then €19.99 per year. Cancel anytime.'),
      findsOneWidget,
    );
    expect(find.text('Try for free'), findsOneWidget);
  });

  testWidgets('the button and the terms follow the selected plan', (
    tester,
  ) async {
    final store = FakePlusStore()..outcome = PurchaseOutcome.cancelled;
    await open(tester, store);
    // the second card only peeks in
    await tester.tapAt(
      tester.getTopLeft(find.text('Monthly')) + const Offset(8, 8),
    );
    await tester.pumpAndSettle();
    expect(find.text('€2.99 per month. Cancel anytime.'), findsOneWidget);
    expect(find.text('Subscribe'), findsOneWidget);
    await tester.ensureVisible(find.text('Lifetime'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lifetime'));
    await tester.pumpAndSettle();
    expect(find.text('Pay once, keep it forever.'), findsOneWidget);
    await tester.tap(find.text('Buy'));
    await tester.pumpAndSettle();
    expect(store.bought, [lifetimePlan]);
    expect(page(), findsOneWidget, reason: 'cancelled');
  });

  testWidgets('without a trial nothing promises one', (tester) async {
    await open(
      tester,
      FakePlusStore(available: const [noTrialYearlyPlan, lifetimePlan]),
    );
    expect(find.textContaining('free'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
    expect(find.text('Best value'), findsOneWidget);
  });

  testWidgets('buying closes it', (tester) async {
    await open(tester, FakePlusStore());
    await tester.tap(find.text('Try for free'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Habitt Plus'), findsOneWidget);
    await dismissWelcome(tester);
    expect(page(), findsNothing);
  });

  testWidgets('a pending payment says so and unlocks later', (tester) async {
    final store = FakePlusStore()..outcome = PurchaseOutcome.pending;
    await open(tester, store);
    await tester.tap(find.text('Try for free'));
    await tester.pumpAndSettle();
    expect(find.textContaining('still being processed'), findsOneWidget);
    store.plus.value = true;
    await tester.pumpAndSettle();
    await dismissWelcome(tester);
    expect(page(), findsNothing);
  });

  testWidgets('restoring finds nothing, fails, then works', (tester) async {
    final store = FakePlusStore();
    await open(tester, store);
    final restore = find.text('Restore purchases');
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(find.text('No Habitt Plus purchase was found.'), findsOneWidget);
    store.restores = null;
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(find.text('That didn’t work. Please try again.'), findsOneWidget);
    store.restores = true;
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await dismissWelcome(tester);
    expect(page(), findsNothing);
  });

  testWidgets('without plans it offers to try again', (tester) async {
    final store = FakePlusStore(available: const []);
    await open(tester, store);
    expect(find.textContaining("Couldn't load plans"), findsOneWidget);
    store.available = allPlans;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try for free'), findsOneWidget);
  });

  testWidgets('the feature that was tapped comes first', (tester) async {
    await open(tester, FakePlusStore(), reason: PaywallReason.sync);
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(
      y('Real-time sync on all your devices'),
      lessThan(y('Advanced stats and insights')),
    );
  });

  testWidgets('fits a small phone, large text and every language', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await open(
        tester,
        FakePlusStore(),
        reason: PaywallReason.syncEnded,
        locale: locale,
        size: const Size(320, 568),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull, reason: '$locale');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
