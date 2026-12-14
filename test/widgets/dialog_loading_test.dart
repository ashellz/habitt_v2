import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/l10n/app_localizations_en.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/dialogs/confirm_restore_backup_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Backup extends BackupProvider {
  _Backup(this.habittOn);

  final bool habittOn;

  @override
  bool get isHabittSyncActive => habittOn;
}

void main() {
  final loc = AppLocalizationsEn();
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> show(
    WidgetTester tester,
    Widget dialog, {
    bool habittOn = false,
  }) => tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),
        ChangeNotifierProvider<BackupProvider>(
          create: (_) => _Backup(habittOn),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: dialog),
      ),
    ),
  );

  testWidgets('the loading circle is inside the button', (tester) async {
    final work = Completer<void>();
    await show(
      tester,
      HabittSyncConfirmDialog(
        title: 'Title',
        desc: 'Desc',
        confirmLabel: loc.delete,
        destructive: true,
        onConfirm: (_) => work.future,
      ),
    );
    await tester.tap(find.text(loc.delete));
    await tester.pump(const Duration(milliseconds: 300));

    final circle = find.byType(CircularProgressIndicator);
    expect(circle, findsOneWidget);
    expect(
      find.ancestor(of: circle, matching: find.byType(NewDefaultButton)),
      findsOneWidget,
    );
    expect(find.text(loc.delete), findsNothing);

    work.completeError(StateError('no'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(circle, findsNothing);
    expect(find.text(loc.delete), findsOneWidget);
  });

  for (final on in [true, false]) {
    testWidgets('importing warns about other devices: $on', (tester) async {
      await show(
        tester,
        Builder(
          builder:
              (context) => ConfirmRestoreBackupDialog(
                cp: context.watch<ColorProvider>(),
              ),
        ),
        habittOn: on,
      );
      expect(
        find.textContaining(loc.habittSyncImportReplaces),
        on ? findsOneWidget : findsNothing,
      );
    });
  }
}
