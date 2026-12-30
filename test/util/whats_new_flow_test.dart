import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/insights/insights_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/services/ask_budget.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/util/whats_new_flow.dart';
import 'package:habitt/widgets/dialogs/whats_new_dialog.dart';
import 'package:provider/provider.dart';

import '../fixtures/insights_app.dart';

class _Habits extends FakeHabitProvider {
  _Habits(super.habits);

  @override
  Future<void> get firstLoadDone async {}
}

class _Backup extends ChangeNotifier implements BackupProvider {
  @override
  String? pendingNotification;

  @override
  bool isHabittSyncActive = false;

  @override
  bool habittSyncEnded = false;

  @override
  DateTime? habittSyncFreeUntil;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Access implements WhatsNewAccess {
  _Access({bool plus = false, this.known = true}) : plus = ValueNotifier(plus);

  final ValueNotifier<bool> plus;
  bool known;

  @override
  bool get hasPlus => plus.value;

  @override
  Listenable get changes => plus;

  @override
  Future<bool> isKnown() async => known;
}

class _App {
  late InsightsApp app;
  late PreferencesProvider prefs;
  late StateProvider state;
  final backup = _Backup();
  late BuildContext home;

  Future<void> start(WidgetTester tester, {bool plus = false}) async {
    app = await InsightsApp.create(plus: plus);
    prefs = PreferencesProvider(app.prefs)..init();
    state = StateProvider(app.prefs);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ColorProvider(app.prefs)),
          ChangeNotifierProvider<PreferencesProvider>.value(value: prefs),
          ChangeNotifierProvider<StateProvider>.value(value: state),
          ChangeNotifierProvider<HabitProvider>(
            create: (_) => _Habits(app.habits.habits),
          ),
          ChangeNotifierProvider<InsightsProvider>.value(value: app.insights),
          ChangeNotifierProvider<SupportProvider>.value(value: app.support),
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
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                home = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> run(WidgetTester tester, _Access access) async {
    unawaited(maybeShowWhatsNew(home, access: access));
    await tester.pumpAndSettle();
  }

  /// Left open it would still count as running in the next test.
  Future<void> close(WidgetTester tester) async {
    Navigator.of(home).popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
  }

  bool get due => shouldShowWhatsNew(lastSeenVersion: prefs.lastSeenVersion);
}

void main() {
  final popup = find.byType(WhatsNewDialog);

  testWidgets('shows once, also when it is swiped or tapped away', (
    tester,
  ) async {
    final app = _App();
    await app.start(tester);
    await app.run(tester, _Access());
    expect(popup, findsOneWidget);

    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(popup, findsNothing);
    expect(app.due, isFalse);

    await app.run(tester, _Access());
    expect(popup, findsNothing);
    await app.close(tester);
  });

  testWidgets('two calls at once show it once', (tester) async {
    final app = _App();
    await app.start(tester);
    unawaited(maybeShowWhatsNew(app.home, access: _Access()));
    await app.run(tester, _Access());
    expect(popup, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('stays due while Plus is unknown', (tester) async {
    final app = _App();
    await app.start(tester);
    final access = _Access(known: false);
    await app.run(tester, access);
    expect(popup, findsNothing);
    expect(app.due, isTrue);
    expect(app.app.support.claimedToday, isFalse);

    access.known = true;
    await app.run(tester, access);
    expect(popup, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('waits for a celebration, a sync notice and open sheets', (
    tester,
  ) async {
    final app = _App();
    await app.start(tester);

    app.state.streakCelebrationPendingOrActive = true;
    await app.run(tester, _Access());
    expect(popup, findsNothing);
    app.state.streakCelebrationPendingOrActive = false;

    app.backup.pendingNotification = 'x';
    await app.run(tester, _Access());
    expect(popup, findsNothing);
    app.backup.pendingNotification = null;

    unawaited(
      showDialog<void>(context: app.home, builder: (_) => const Text('other')),
    );
    await tester.pumpAndSettle();
    await app.run(tester, _Access());
    expect(popup, findsNothing);
    expect(app.due, isTrue);
    expect(app.app.support.claimedToday, isFalse);
    await app.close(tester);
  });

  testWidgets("without Plus it takes the day's ask, or waits for a free day", (
    tester,
  ) async {
    final app = _App();
    await app.start(tester);
    app.app.support.tryClaimAsk(AskKind.review);
    await app.run(tester, _Access());
    expect(popup, findsNothing);
    expect(app.due, isTrue);
    await app.close(tester);
  });

  testWidgets('without Plus no review follows on the same day', (tester) async {
    final app = _App();
    await app.start(tester);
    await app.run(tester, _Access());
    expect(popup, findsOneWidget);
    expect(app.app.support.tryClaimAsk(AskKind.review), isFalse);
    await app.close(tester);
  });

  testWidgets('with Plus it asks for nothing, so no ask is taken', (
    tester,
  ) async {
    final app = _App();
    await app.start(tester, plus: true);
    app.app.support.tryClaimAsk(AskKind.review);
    await app.run(tester, _Access(plus: true));
    expect(popup, findsOneWidget);
    expect(
      tester.widget<WhatsNewDialog>(popup).variant,
      WhatsNewVariant.thanks,
    );
    await app.close(tester);
  });

  testWidgets('turns into the thank-you when Plus starts meanwhile', (
    tester,
  ) async {
    final app = _App();
    app.backup
      ..isHabittSyncActive = true
      ..habittSyncFreeUntil = DateTime(2027, 1, 8);
    await app.start(tester);
    final access = _Access();
    await app.run(tester, access);
    WhatsNewDialog shown() => tester.widget<WhatsNewDialog>(popup);
    expect(shown().variant, WhatsNewVariant.offerSyncing);
    expect(shown().syncFreeUntil, DateTime(2027, 1, 8));

    access.plus.value = true;
    await tester.pumpAndSettle();
    expect(shown().variant, WhatsNewVariant.thanks);
    await app.close(tester);
  });

  testWidgets('See Insights closes it and opens Insights', (tester) async {
    final app = _App();
    await app.start(tester);
    await app.run(tester, _Access());
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See Insights'));
    await tester.pumpAndSettle();
    expect(popup, findsNothing);
    expect(find.byType(InsightsPage), findsOneWidget);
    expect(app.due, isFalse);
    await app.close(tester);
  });
}
