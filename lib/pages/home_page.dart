import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:habitt/pages/main_pages/calendar_page.dart';
import 'package:habitt/pages/main_pages/habits_page.dart';
import 'package:habitt/pages/main_pages/main_page.dart';
import 'package:habitt/pages/main_pages/profile_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/category_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/health_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/stats_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/services/main_tab_controller.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/util/plus_thanks_flow.dart';
import 'package:habitt/util/streak_moment.dart';
import 'package:habitt/util/whats_new_flow.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_ended_dialog.dart';
import 'package:habitt/widgets/habitt_sync/keep_data_dialog.dart';
import 'package:habitt/widgets/dialogs/health_restore_dialog.dart';
import 'package:habitt/widgets/dialogs/outdated_other_device_dialog.dart';
import 'package:habitt/widgets/dialogs/premade_health_sync_dialog.dart';
import 'package:habitt/widgets/dialogs/restore_choice_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/util/supports_liquid_glass.dart';
import 'package:habitt/util/sync_progress_overlay.dart';
import 'package:habitt/util/update_last_date.dart';
import 'package:habitt/widgets/default/new_bottom_nav_bar.dart';
import 'package:habitt/widgets/home_page/thin_sync_indicator.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  int _currentPageIndex = 0;
  int _lifecycleTick = 0;
  bool _supportsLiquidGlass = false;
  late final StatusOverlayPopupController _statusPopup;
  VoidCallback? _backupListener;
  VoidCallback? _timerListener;

  bool _outdatedPeerDialogHandled = false;
  static const String _outdatedPeerWarningShownKey =
      'outdatedPeerVersionWarningShown_v1';

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    final categoryProvider = context.read<CategoryProvider>();

    if (state == AppLifecycleState.paused) {
      context.read<BackupProvider>()
        ..flushPendingSyncIfNeeded()
        ..pauseRealtime();
    }

    if (state == AppLifecycleState.resumed) {
      context.read<BackupProvider>().resumeRealtime();
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final backupProvider = context.read<BackupProvider>();

        await context.read<TimerProvider>().syncOnResume();

        await updateLastOpenedDate(
          context.read<HabitProvider>(),
          context.read<StateProvider>(),
          context.read<StatsProvider>(),
        );

        unawaited(_syncHealth());
        unawaited(context.read<SupportProvider>().refreshSupporter());

        categoryProvider.reorderCategoriesBasedOnTime();

        // Always look for other devices' changes on resume, however briefly
        // the app was away: switching from the phone to the tablet and back
        // should show what was done there right away. The full cycle also
        // uploads anything pending here. With nothing new it's a couple of
        // listing calls, and the progress overlay stays hidden.
        await backupProvider.performSync();
        if (!mounted) {
          return;
        }
        context.read<StatsProvider>().addShouldRefresh(
          StatsType.perfectDaysStreak,
        );
        setState(() {
          _lifecycleTick += 1;
        });

        if (mounted) {
          await runStreakMoment(context);
        }

        // still due if the launch check was skipped (something was open)
        if (mounted) {
          await maybeShowWhatsNew(context);
        }
        if (mounted) await maybeShowPlusThanks(context);
      });
    }
  }

  // Do the same thing on initialization
  @override
  void initState() {
    super.initState();

    _statusPopup = StatusOverlayPopupController(vsync: this);

    _checkLiquidGlassSupport();

    // Set default to home page (index 0)
    _currentPageIndex = 0;

    MainTabController.register(_resetToMainTab);

    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final backupProvider = context.read<BackupProvider>();

      // Show popup for any notification queued before the widget mounted
      // (e.g. Drive scope revoked during initialize()).
      _maybeShowBackupNotification(backupProvider);

      _backupListener = () {
        if (!mounted) return;
        _maybeShowBackupNotification(context.read<BackupProvider>());
        _maybeShowSyncOverlay();
        _maybeShowOutdatedPeerDialog(context.read<BackupProvider>());
        _maybeShowHealthRestoreNotice(context.read<BackupProvider>());
        _maybeAskWhichDataToKeep(context.read<BackupProvider>());
      };
      backupProvider.addListener(_backupListener!);

      final timerProvider = context.read<TimerProvider>();
      _maybeShowTimerCompletionToast(timerProvider);
      _timerListener = () => _maybeShowTimerCompletionToast(timerProvider);
      timerProvider.addListener(_timerListener!);

      final stateProvider = context.read<StateProvider>();
      final statsProvider = context.read<StatsProvider>();

      await updateLastOpenedDate(
        context.read<HabitProvider>(),
        stateProvider,
        statsProvider,
      );
      unawaited(_syncHealth());
      await backupProvider.initializationDone;

      // a restore choice dismissed in an earlier run: syncing stays paused
      // until it's answered, so ask again (still dismissible)
      if (backupProvider.pendingRestoreDecision && mounted) {
        await showDialogSheet<void>(
          context: context,
          builder: (_) => const RestoreChoiceDialog(),
        );
      }

      await backupProvider.performSync();
      // a restore that finished before the listener was attached
      _maybeShowHealthRestoreNotice(backupProvider);
      // or a question that was found before it
      _maybeAskWhichDataToKeep(backupProvider);

      if (mounted) {
        statsProvider.addShouldRefresh(StatsType.perfectDaysStreak);
      }

      if (stateProvider.shouldUpdateStreaks && mounted) {
        context.read<HabitProvider>().assignStreaks();
        stateProvider.shouldUpdateStreaks = false;
      }

      if (!mounted) return;
      setState(() {
        _lifecycleTick += 1;
      });

      if (mounted) {
        await runStreakMoment(context);
      }

      // launch only, after the streak moment so the two never overlap
      if (mounted) {
        await maybeShowWhatsNew(context);
      }
      if (mounted) await maybeShowPlusThanks(context);
    });
  }

  // syncs Health, then tells the user once per app run if its access was
  // revoked (Android) so linked habits aren't silently stale
  Future<void> _syncHealth() async {
    final health = context.read<HealthProvider>();
    await health.syncNow();
    if (!mounted || !health.takeAccessLostNotice()) return;
    await showHealthAccessLostDialog(context);
  }

  // once per restore: compares the restored Health habits with this phone
  Future<void> _maybeShowHealthRestoreNotice(
    BackupProvider backupProvider,
  ) async {
    if (!mounted || !backupProvider.takeHealthRestoreNotice()) return;
    await showHealthRestoreNotice(context);
  }

  void _maybeShowSyncOverlay() {
    if (!mounted) return;
    final bp = context.read<BackupProvider>();
    if (bp.syncPillDismissed) return;
    if (bp.syncState != SyncState.syncing) return;
    final hasIncomingWork = bp.syncTotalDeltas > 0 || bp.syncHasBackup;
    final showUpload =
        bp.syncIsUploading &&
        context.read<PreferencesProvider>().showUploadActivity;
    if (hasIncomingWork || showUpload || bp.syncIsOptimizing) {
      SyncProgressOverlay.showIfNeeded(
        context,
        bp,
        context.read<ColorProvider>(),
      );
    }
  }

  // per session dialog if incoming delta version is outdated
  Future<void> _maybeShowOutdatedPeerDialog(
    BackupProvider backupProvider,
  ) async {
    if (_outdatedPeerDialogHandled) return;
    if (!backupProvider.outdatedPeerVersionDetected) return;

    _outdatedPeerDialogHandled = true;
    backupProvider.clearOutdatedPeerVersionDetected();

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_outdatedPeerWarningShownKey) ?? false) return;
    await prefs.setBool(_outdatedPeerWarningShownKey, true);

    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    await showDialogSheet(
      context: context,
      builder: (dialogContext) => OutdatedOtherDeviceDialog(loc: loc),
    );
  }

  bool _askedWhichDataToKeep = false;

  // Habitt Sync found other habits than this phone's. Asked once per launch;
  // after that the Backup & Sync screen leads to it.
  void _maybeAskWhichDataToKeep(BackupProvider backupProvider) {
    if (_askedWhichDataToKeep || backupProvider.keepQuestion == null) return;
    _askedWhichDataToKeep = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(askWhichDataToKeep(context));
    });
  }

  void _maybeShowBackupNotification(BackupProvider backupProvider) {
    final pending = backupProvider.pendingNotification;
    if (pending == null) return;
    backupProvider.clearPendingNotification();
    if (pending == BackupProvider.habittSyncEndedNotice ||
        pending == BackupProvider.habittSyncFreeUntilNotice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          pending == BackupProvider.habittSyncEndedNotice
              ? showHabittSyncEndedDialog(context)
              : showHabittSyncFreeUntilDialog(context),
        );
      });
      return;
    }
    final loc = AppLocalizations.of(context)!;
    final message = switch (pending) {
      BackupProvider.habittSyncFailedNotice => loc.syncFailed,
      BackupProvider.habittSyncRemovedNotice => loc.habittSyncRemovedNotice,
      BackupProvider.driveRevokedNotice => loc.driveAccessRevoked,
      _ => pending,
    };
    _statusPopup.show(
      context: context,
      cp: context.read<ColorProvider>(),
      title: message,
      isError: true,
    );
  }

  void _maybeShowTimerCompletionToast(TimerProvider timerProvider) {
    final habitName = timerProvider.pendingCompletionToastHabitName;
    if (habitName == null) return;
    final icon = timerProvider.pendingCompletionToastIcon ?? '';
    timerProvider.clearPendingCompletionToast();
    if (!mounted) return;
    final body = AppLocalizations.of(
      context,
    )!.timerCompletedNotificationBody(habitName);
    _statusPopup.show(
      context: context,
      cp: context.read<ColorProvider>(),
      title: icon.isNotEmpty ? '$icon $body' : body,
      isError: false,
    );
  }

  @override
  void dispose() {
    MainTabController.unregister(_resetToMainTab);
    if (_backupListener != null) {
      try {
        context.read<BackupProvider>().removeListener(_backupListener!);
      } catch (_) {}
    }
    if (_timerListener != null) {
      try {
        context.read<TimerProvider>().removeListener(_timerListener!);
      } catch (_) {}
    }
    _statusPopup.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkLiquidGlassSupport() async {
    final supports = await supportsLiquidGlass();
    setState(() {
      _supportsLiquidGlass = supports;
    });
  }

  void _resetToMainTab() {
    if (_currentPageIndex != 0 && mounted) {
      setState(() {
        _currentPageIndex = 0;
      });
    }
  }

  void _onPageChangedByNavBar(int index) {
    if (_currentPageIndex != index) {
      final stateProvider = context.read<StateProvider>();

      setState(() {
        _currentPageIndex = index;
      });

      if (index == 2) {
        context.read<StatsProvider>().refreshStats();
      }

      if (stateProvider.shouldUpdateStreaks) {
        context.read<HabitProvider>().assignStreaks();
        stateProvider.shouldUpdateStreaks = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    final pages = [
      MainPage(isActive: _currentPageIndex == 0, lifecycleTick: _lifecycleTick),
      const HabitsPage(),
      CalendarPage(isActive: _currentPageIndex == 2),
      const ProfilePage(),
    ];

    return Scaffold(
      body: Stack(
        children: <Widget>[
          //Page
          Stack(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(opacity: animation, child: child);
                },
                child: IndexedStack(
                  key: ValueKey<int>(_currentPageIndex),
                  index: _currentPageIndex,
                  children: pages,
                ),
              ),
            ],
          ),

          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: const ThinSyncIndicator(),
          ),

          // Floating nav bar
          Positioned(
            left: _supportsLiquidGlass ? 12 : 0,
            right: _supportsLiquidGlass ? 12 : 0,
            bottom:
                isIOS
                    ? _supportsLiquidGlass
                        ? -MediaQuery.of(context).padding.bottom + 5
                        : -MediaQuery.of(context).padding.bottom
                    : 0,
            child: SafeArea(
              bottom: Platform.isIOS ? true : false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NewBottomNavBar(
                    currentIndex: _currentPageIndex,
                    onItemTapped: _onPageChangedByNavBar,
                    supportsLiquidGlass: _supportsLiquidGlass,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NavItemData {
  NavItemData({
    required this.id,
    required this.svgPath,
    required this.defaultLabel,
  });

  final String id;
  final String svgPath;
  final String defaultLabel;
}
