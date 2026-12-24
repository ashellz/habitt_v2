import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/notification_sounds.dart';
import 'package:habitt/widgets/notification/sound_picker_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> picked;

  setUp(() {
    picked = [];
    for (final channel in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
  });
  tearDown(() => BillingService.plus.value = false);

  Future<void> open(WidgetTester tester, String selected) async {
    tester.view.physicalSize =
        const Size(390, 1100) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ColorProvider(prefs),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => showSoundPickerSheet(
                        context: context,
                        selectedKey: selected,
                        onSelected: picked.add,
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

  final locks = find.byIcon(Icons.lock_outline_rounded);

  testWidgets('without Plus only the sound in use and the defaults are free', (
    tester,
  ) async {
    await open(tester, NotificationSounds.numberedKeys[1]);
    expect(locks, findsNWidgets(NotificationSounds.numberedKeys.length - 1));

    await tester.tap(find.text('Sound 1'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(picked, isEmpty);

    final loc = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.text(loc.notificationSoundSystemDefault));
    await tester.pumpAndSettle();
    // still free, so a look around doesn't lose it
    expect(locks, findsNWidgets(NotificationSounds.numberedKeys.length - 1));
    expect(picked, [NotificationSounds.systemKey]);
  });

  testWidgets('with Plus nothing is locked', (tester) async {
    BillingService.plus.value = true;
    await open(tester, NotificationSounds.defaultKey);
    expect(locks, findsNothing);
  });
}
