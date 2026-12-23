import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_ended_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Backup extends BackupProvider {
  final date = Completer<DateTime?>();

  @override
  Future<DateTime?> habittSyncDeletionDate() => date.future;
}

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('says when synced data is deleted, once known: $locale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final backup = _Backup();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
            ChangeNotifierProvider<BackupProvider>(create: (_) => backup),
          ],
          child: MaterialApp(
            locale: locale,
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
                      onPressed: () => showHabittSyncEndedDialog(context),
                      child: const Text('open'),
                    ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final loc = await AppLocalizations.delegate.load(locale);
      expect(find.textContaining(loc.plusSyncEndedDesc), findsOneWidget);

      backup.date.complete(DateTime(2027, 2, 9));
      await tester.pumpAndSettle();
      expect(find.textContaining('2027'), findsOneWidget);
      expect(find.textContaining(loc.plusSyncEndedDesc), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
