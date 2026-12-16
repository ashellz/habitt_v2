import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _loc = AppLocalizationsEn();

class _FakeBackup extends BackupProvider {
  final calls = <String>[];

  @override
  bool get restoreDecisionIsICloud => false;

  @override
  Future<void> confirmMerge() async => calls.add('merge');

  @override
  Future<void> confirmReplace() async => calls.add('useCloud');

  @override
  Future<void> confirmUploadMine() async => calls.add('useDevice');
}

void main() {
  late SharedPreferences prefs;
  late _FakeBackup backup;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    backup = _FakeBackup();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
          ChangeNotifierProvider<BackupProvider>.value(value: backup),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed:
                        () => showDialogSheet<void>(
                          context: context,
                          builder: (_) => const RestoreChoiceDialog(),
                        ),
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tap(tester, 'open');
  }

  testWidgets('merge is preselected and needs no confirmation', (tester) async {
    await open(tester);
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.calls, ['merge']);
    expect(find.byType(RestoreChoiceDialog), findsNothing);
  });

  testWidgets('using this device is confirmed first', (tester) async {
    await open(tester);
    await tap(tester, _loc.useThisDevice);
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.calls, isEmpty);
    await tap(tester, _loc.replaceCloudBackup);
    expect(backup.calls, ['useDevice']);
    expect(find.byType(RestoreChoiceDialog), findsNothing);
  });

  testWidgets('using the cloud backup is confirmed first', (tester) async {
    await open(tester);
    await tap(tester, _loc.useCloud('Google Drive'));
    await tap(tester, _loc.habittSyncContinue);
    expect(backup.calls, isEmpty);
    await tap(tester, _loc.overwrite);
    expect(backup.calls, ['useCloud']);
    expect(find.byType(RestoreChoiceDialog), findsNothing);
  });

  testWidgets('cancelling a confirmation keeps the question open', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, _loc.useThisDevice);
    await tap(tester, _loc.habittSyncContinue);
    await tap(tester, _loc.cancel);
    expect(backup.calls, isEmpty);
    expect(find.byType(RestoreChoiceDialog), findsOneWidget);
  });
}
