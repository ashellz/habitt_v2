import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/pages/other_pages/support_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => BillingService.plus.value = false);

  Future<AppLocalizations> open(WidgetTester tester, Locale locale) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ColorProvider(prefs),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SupportPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(locale);
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('Plus comes before Ko-fi: $locale', (tester) async {
      final loc = await open(tester, locale);
      expect(
        tester.getTopLeft(find.text('Habitt Plus')).dy,
        lessThan(tester.getTopLeft(find.text(loc.buyMeACoffee)).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Plus opens the paywall', (tester) async {
    final loc = await open(tester, const Locale('en'));
    await tester.tap(find.text(loc.plusGet));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  testWidgets('with Plus only Ko-fi is left', (tester) async {
    BillingService.plus.value = true;
    final loc = await open(tester, const Locale('en'));
    expect(find.text('Habitt Plus'), findsNothing);
    expect(find.text(loc.donate), findsOneWidget);
  });
}
