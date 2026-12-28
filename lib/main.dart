import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:cupertino_native_better/components/tab_bar.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:habitt/config/feature_flags.dart';
import 'package:habitt/firebase_options.dart';
import 'package:habitt/hive/hive_adapters.dart';
import 'package:habitt/hive/hive_registrar.g.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/home_page.dart';
import 'package:habitt/pages/main_pages/settings_page.dart';
import 'package:habitt/pages/onboarding/onboarding_pages.dart';
import 'package:habitt/providers/calendar_provider.dart';
import 'package:habitt/providers/category_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/providers/language_provider.dart';
import 'package:habitt/providers/state_provider.dart';
import 'package:habitt/providers/theme_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/habit_stats_provider.dart';
import 'package:habitt/providers/health_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/stats_provider.dart';
import 'package:habitt/providers/support_provider.dart';
import 'package:habitt/providers/sync_devices_provider.dart';
import 'package:habitt/providers/timer_provider.dart';
import 'package:habitt/services/account_actions.dart';
import 'package:habitt/services/decision_store.dart';
import 'package:habitt/services/insights/insights_store.dart';
import 'package:habitt/services/widget_launch_handler.dart';
import 'package:habitt/services/widget_snapshot_service.dart';
import 'package:habitt/services/watch_sync_service.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/services/notification_service.dart';
import 'package:habitt/services/notification_action_handler.dart';
import 'package:habitt/services/notification_sounds.dart';
import 'package:habitt/services/pending_completion_queue.dart';
import 'package:habitt/services/pending_day_goal_queue.dart';
import 'package:habitt/services/habit_route_tracker.dart';
import 'package:habitt/services/habitt_sync/habitt_sync_bootstrap.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final tp = await ThemeProvider.initFromPrefs(prefs);
  final languageProvider = LanguageProvider.fromPrefs(prefs);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  try {
    await BillingService.init();
  } catch (e, st) {
    debugPrint('BillingService failed to initialize: $e\n$st');
  }

  await Hive.initFlutter();
  Hive.registerAdapters();
  if (!Hive.isAdapterRegistered(2)) {
    Hive.registerAdapter(ScheduleTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(5)) {
    Hive.registerAdapter(PremadeHabitTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(6)) {
    Hive.registerAdapter(HabitTrackingTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(7)) {
    Hive.registerAdapter(HabitNotificationTimeAdapter());
  }
  if (!Hive.isAdapterRegistered(8)) {
    Hive.registerAdapter(HealthMetricTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(9)) {
    Hive.registerAdapter(HealthWorkoutTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(10)) {
    Hive.registerAdapter(HealthSessionDetailAdapter());
  }
  if (!Hive.isAdapterRegistered(34)) {
    Hive.registerAdapter(LegacyHabitTrackingTypeAdapter());
  }
  await Hive.openBox<Habit>('habits');
  await Hive.openBox<Day>('days');

  final timerCompletedChannel = NotificationChannel(
    channelGroupKey: 'basic_channel_group',
    channelKey: 'timer_completed_channel',
    channelName: 'Timer finished',
    channelDescription:
        'Alerts when a habit timer reaches its target while the app is '
        'in the background. Plays the completion sound; while the app is '
        'open the in-app sound covers it and this alert is cancelled.',
    soundSource: 'resource://raw/completion',
    playSound: true,
  );

  await AwesomeNotifications().initialize(
    // Android status bar icon: a transparent white glyph (the launcher icon
    // would show as a plain square). Ignored on iOS.
    'resource://drawable/res_notification_icon',
    [
      NotificationChannel(
        channelGroupKey: 'basic_channel_group',
        channelKey: 'basic_channel',
        channelName: 'Main notifications',
        channelDescription: 'Notification channel for production',
      ),
      // one channel per sound, required by android
      for (final key in NotificationSounds.keys)
        NotificationChannel(
          channelGroupKey: 'basic_channel_group',
          channelKey: NotificationSounds.channelKey(key),
          channelName: 'Reminders ($key)',
          channelDescription: 'Habit reminders using sound $key',
          soundSource: NotificationSounds.resource(key),
          playSound: true,
        ),
      // alarm-style reminders: rings with the system alarm sound until dismissed
      NotificationChannel(
        channelGroupKey: 'basic_channel_group',
        channelKey: NotificationService.alarmChannelKey,
        channelName: 'Habit alarms',
        channelDescription:
            'Alarm-style reminders that keep ringing until dismissed',
        importance: NotificationImportance.Max,
        defaultRingtoneType: DefaultRingtoneType.Alarm,
        criticalAlerts: true,
        locked: true,
        playSound: true,
        enableVibration: true,
      ),
      // Android alarms whose sound is played natively on the alarm stream
      // (AlarmRingService), so the notification itself stays quiet.
      NotificationChannel(
        channelGroupKey: 'basic_channel_group',
        channelKey: NotificationService.alarmSilentChannelKey,
        channelName: 'Habit alarms',
        channelDescription:
            'Alarm-style reminders that keep ringing until dismissed',
        importance: NotificationImportance.Max,
        locked: true,
        playSound: false,
        enableVibration: false,
      ),
      // basic channel is used by the system default option, same as this notification update never happened
      timerCompletedChannel,
    ],
    channelGroups: [
      NotificationChannelGroup(
        channelGroupKey: 'basic_channel_group',
        channelGroupName: 'Basic group',
      ),
    ],
    debug: kDebugMode,
  );

  // initialize() only applies a channel's config the first time that key is
  // ever seen — on iOS it's cached in UserDefaults and survives force-quit,
  // so earlier config changes to this channel (e.g. enabling its sound)
  // would otherwise never reach devices that already created it. forceUpdate
  // makes sure it always matches the definition above.
  await AwesomeNotifications().setChannel(
    timerCompletedChannel,
    forceUpdate: true,
  );

  // registering on tap and button listeners from notification
  await NotificationActionHandler.registerListeners();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (kHabittSyncEnabled) await HabittSyncBootstrap.init();
  // also reports a reload, which is how an email address gets confirmed
  BillingService.followAccount(FirebaseAuth.instance.userChanges());

  // init backup provider, not awaited so it doesn't freeze splash
  // homepage makes sure its initalized before performing sync
  // devices syncing through Drive and which one reads Health, shared by the
  // backup (fills it) and Health (follows it) providers
  final syncDevicesProvider = SyncDevicesProvider()..ensureLoaded();
  // loaded first: the backup sends it along
  final profileProvider = ProfileProvider(prefs);
  await profileProvider.load();
  final backupProvider = BackupProvider(
    syncDevices: syncDevicesProvider,
    profile: profileProvider,
    decisions: DecisionStore.of(prefs),
  );
  backupProvider.initialize();

  if (!kHabittSyncEnabled) {
    unawaited(logOutIfDeletedElsewhere(sync: null, backup: backupProvider));
  }

  final notificationsProvider = NotificationsProvider(prefs);
  // sync service with provider (user prefs)
  NotificationService.globalSoundKey = notificationsProvider.globalSoundKey;

  runApp(
    MultiProvider(
      providers: [
        // 1. StatsProvider: No dependencies.
        ChangeNotifierProvider(
          create: (_) => StatsProvider(prefs: prefs),
          lazy: false,
        ),
        ChangeNotifierProvider(create: (_) => ColorProvider(prefs)),

        // Independent provider
        ChangeNotifierProvider<ThemeProvider>.value(value: tp),
        ChangeNotifierProvider<LanguageProvider>.value(value: languageProvider),

        ChangeNotifierProvider<NotificationsProvider>.value(
          value: notificationsProvider,
        ),

        // 2. HabitProvider: Depends on StatsProvider and NotificationsProvider.
        ChangeNotifierProxyProvider2<
          StatsProvider,
          NotificationsProvider,
          HabitProvider
        >(
          create: (_) => HabitProvider(),
          update: (_, stats, notifications, previous) {
            return previous!
              ..updateDependencies(stats)
              ..attachNotificationsProvider(notifications);
          },
          lazy: false,
        ),

        ChangeNotifierProxyProvider<HabitProvider, HabitStatsProvider>(
          create: (_) => HabitStatsProvider(),
          update: (_, habitProvider, previous) {
            final provider = previous ?? HabitStatsProvider();
            provider.attachHabitProvider(habitProvider);
            habitProvider.attachHabitStatsProvider(provider);
            return provider;
          },
          lazy: false,
        ),

        // InsightsProvider (advanced stats): reads from HabitProvider one-way
        // and calculates only when a screen asks. See docs/advanced_stats.md.
        if (kAdvancedStatsEnabled)
          ChangeNotifierProxyProvider<HabitProvider, InsightsProvider>(
            create:
                (_) => InsightsProvider(
                  store: InsightsStore(prefs),
                  readHasPlus: () => BillingService.hasPlus,
                  accessChanges: BillingService.plus,
                  canBuyPlus: BillingService.canBuyPlus,
                ),
            update:
                (_, habitProvider, previous) =>
                    previous!..attachHabitProvider(habitProvider),
          ),

        // 3. CategoryProvider: Depends on HabitProvider.
        ChangeNotifierProxyProvider<HabitProvider, CategoryProvider>(
          // Create the initial instance of CategoryProvider.
          create: (_) => CategoryProvider(null),

          // Update the existing instance when HabitProvider changes.
          update:
              (_, habitProvider, previous) =>
                  previous!..updateDependencies(habitProvider),
        ),

        // 4. StateProvider: No dependencies.
        ChangeNotifierProvider(create: (_) => StateProvider(prefs)),
        ChangeNotifierProvider(create: (_) => CalendarProvider()),
        ChangeNotifierProvider(create: (_) => PreferencesProvider(prefs)),

        ChangeNotifierProvider(
          create:
              (_) => SupportProvider(
                prefs,
                readSupporter: () => BillingService.hasPlus,
                checkSupporter: BillingService.refresh,
                accessChanges: BillingService.plus,
              ),
          lazy: false,
        ),

        ChangeNotifierProxyProvider2<
          HabitProvider,
          PreferencesProvider,
          TimerProvider
        >(
          create: (_) => TimerProvider(prefs),
          update: (_, habitProvider, preferencesProvider, previous) {
            previous!.attachHabitProvider(habitProvider);
            previous.attachPreferencesProvider(preferencesProvider);
            habitProvider.onHabitDeactivated = previous.clearTimerIfActive;
            return previous;
          },
        ),

        // HealthProvider: reads from HabitProvider one-way, same shape as
        // TimerProvider above. HabitProvider has no dependency back on it.
        ChangeNotifierProvider<SyncDevicesProvider>.value(
          value: syncDevicesProvider,
        ),
        ChangeNotifierProxyProvider<HabitProvider, HealthProvider>(
          create: (_) => HealthProvider(devices: syncDevicesProvider),
          update: (_, habitProvider, previous) {
            previous!.attachHabitProvider(habitProvider);
            return previous;
          },
        ),

        // Name and photo. BackupProvider sends them along with the habits.
        ChangeNotifierProvider<ProfileProvider>.value(value: profileProvider),

        // HabittSyncProvider: no dependencies. BackupProvider syncs with it
        // once this device is linked.
        if (kHabittSyncEnabled)
          ChangeNotifierProvider(
            create: (_) {
              final sync = HabittSyncProvider(prefs: prefs);
              backupProvider.attachHabittSync(sync);
              unawaited(
                logOutIfDeletedElsewhere(sync: sync, backup: backupProvider),
              );
              return sync;
            },
            lazy: false,
          ),

        // 5. BackupProvider: Depends on HabitProvider for post-merge refresh.
        ChangeNotifierProxyProvider<HabitProvider, BackupProvider>(
          create: (_) => backupProvider,
          update: (_, habitProvider, previous) {
            habitProvider.attachBackupProvider(previous!);
            return previous..attachHabitProvider(habitProvider);
          },
        ),
      ],
      child: MyApp(prefs: prefs),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // finds pending button presses to complete and completes once app opened
    NotificationActionHandler.drainPending = _drainPendingCompletions;

    _scheduleNotifications();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) WidgetSnapshotService.start(context);
      await NotificationActionHandler.handleColdStart();
      NotificationActionHandler.consumePendingRoute();
      await _drainPendingCompletions();
      await WatchSyncService.start(
        onAcksChanged: () => WidgetSnapshotService.instance?.markDirty(),
        afterDrain: () async => WidgetSnapshotService.instance?.flush(),
      );
      await WatchSyncService.instance?.drain();
      await WidgetLaunchHandler.start();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WidgetSnapshotService.instance?.dispose();
    WatchSyncService.instance?.dispose();
    if (NotificationActionHandler.drainPending == _drainPendingCompletions) {
      NotificationActionHandler.drainPending = null;
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      NotificationActionHandler.consumePendingRoute();
      _drainPendingCompletions();
      WatchSyncService.instance?.drain();
      // the day or part of day may have changed while away, and a write
      // made in the background may not have reached the widgets
      WidgetSnapshotService.instance?.resumed();
    } else if (state == AppLifecycleState.paused) {
      // leave the widgets current before the app is suspended
      WidgetSnapshotService.instance?.flush();
    }
  }

  Future<void> _scheduleNotifications() async {
    final notificationsProvider = context.read<NotificationsProvider>();
    final isAllowed = await NotificationService.areNotificationsAllowed();

    // Only schedule if user has granted permissions
    if (isAllowed) {
      await NotificationService.scheduleAllNotifications(notificationsProvider);
    }
  }

  // for each pending completion from the notification
  // it completes a habit if it isnt already completed
  // it does check for which day it was completed on
  Future<void> _drainPendingCompletions() async {
    await _drainPendingDayGoals();
    final pending = await PendingCompletionQueue.peek();
    debugPrint('[NOTIF_DRAIN] peek found ${pending.length} pending');
    if (pending.isEmpty) return;

    final ctx = NotificationActionHandler.navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) {
      debugPrint('[NOTIF_DRAIN] navigator not ready — keeping queue');
      return;
    }
    final habitProvider = ctx.read<HabitProvider>();
    if (!habitProvider.isInitialized) {
      debugPrint('[NOTIF_DRAIN] habits not loaded yet — keeping queue');
      return;
    }
    final stateProvider = ctx.read<StateProvider>();
    for (final p in pending) {
      habitProvider.applyDeferredCompletion(
        p.habitId,
        p.day,
        ctx,
        stateProvider,
      );
    }

    // remove pending from prefs
    await PendingCompletionQueue.removeAll(pending);
    debugPrint('[NOTIF_DRAIN] processed ${pending.length} entries');
  }

  /// Applies "Count it" presses from the goal check-in notification. Entries
  /// for a past day are dropped: a lighter goal is for today only.
  Future<void> _drainPendingDayGoals() async {
    final pending = await PendingDayGoalQueue.peek();
    if (pending.isEmpty) return;
    final ctx = NotificationActionHandler.navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final habitProvider = ctx.read<HabitProvider>();
    if (!habitProvider.isInitialized) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final p in pending) {
      if (p.day != today) continue;
      await habitProvider.setTodayGoal(p.habitId, p.goal);
    }
    await PendingDayGoalQueue.removeAll(pending);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final languageProvider = context.watch<LanguageProvider>();
    final systemUiOverlayStyle =
        cp.isDark
            ? const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.light,
              systemNavigationBarContrastEnforced: false,
            )
            : const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            );

    // Choose base ColorScheme based on theme provider state
    final baseScheme =
        cp.isDark
            ? ColorScheme.dark(
              primary: cp.main,
              secondary: cp.secondaryButton,
              surface: cp.bg,
              error: cp.fail,
              onPrimary: cp.bg,
              onSecondary: cp.text,
              onSurface: cp.text,
              onError: cp.bg,
            )
            : ColorScheme.light(
              primary: cp.main,
              secondary: cp.secondaryButton,
              surface: cp.bg,
              error: cp.fail,
              onPrimary: cp.bg,
              onSecondary: cp.text,
              onSurface: cp.text,
              onError: cp.bg,
            );

    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'Satoshi',
      colorScheme: baseScheme,
      scaffoldBackgroundColor: cp.bg,
      textTheme: ThemeData(
        brightness: cp.isDark ? Brightness.dark : Brightness.light,
      ).textTheme.apply(
        fontFamily: 'Satoshi',
        bodyColor: cp.text,
        displayColor: cp.text,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cp.main,
          foregroundColor: cp.bg,
          shape: const StadiumBorder(),
        ),
      ),
    );

    Widget getHomePage() {
      final didOnboard = widget.prefs.getBool('didOnboard');
      if (didOnboard == null || !didOnboard) {
        return const OnboardingPages();
      } else {
        return const HomePage();
      }
    }

    final platform = Theme.of(context).platform;
    final isIOS = platform == TargetPlatform.iOS;

    final cupertinoTheme = CupertinoThemeData(
      brightness: cp.isDark ? Brightness.dark : Brightness.light,
      primaryColor: cp.main,
      textTheme: CupertinoTextThemeData(
        textStyle: TextStyle(fontFamily: 'Satoshi', color: cp.text),
        actionTextStyle: TextStyle(fontFamily: 'Satoshi', color: cp.text),
        navTitleTextStyle: TextStyle(
          fontFamily: 'Satoshi',
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: cp.text,
        ),
        navLargeTitleTextStyle: TextStyle(
          fontFamily: 'Satoshi',
          fontSize: 34,
          fontWeight: FontWeight.w700,
          color: cp.text,
        ),
        navActionTextStyle: TextStyle(
          fontFamily: 'Satoshi',
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: cp.text,
        ),
      ),
    );

    final app =
        isIOS
            ? CupertinoApp(
              navigatorKey: NotificationActionHandler.navigatorKey,
              navigatorObservers: [
                CNTabBarRouteObserver(),
                HabitRouteTracker(),
              ],
              title: 'habitt',
              debugShowCheckedModeBanner: false,
              theme: cupertinoTheme,
              locale: languageProvider.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) {
                return Theme(
                  data: theme,
                  child: CupertinoTheme(
                    data: cupertinoTheme,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(fontFamily: 'Satoshi', color: cp.text),
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                );
              },
              routes: {'/settings': (context) => const SettingsPage()},
              home: getHomePage(),
            )
            : MaterialApp(
              navigatorKey: NotificationActionHandler.navigatorKey,
              navigatorObservers: [
                CNTabBarRouteObserver(),
                HabitRouteTracker(),
              ],
              title: 'habitt',
              debugShowCheckedModeBanner: false,
              theme: theme,
              darkTheme: theme,
              themeMode:
                  cp.mode == ColorMode.light
                      ? ThemeMode.light
                      : cp.mode == ColorMode.dark
                      ? ThemeMode.dark
                      : ThemeMode.system,
              locale: languageProvider.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) {
                return DefaultTextStyle.merge(
                  style: TextStyle(fontFamily: 'Satoshi', color: cp.text),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              routes: {'/settings': (context) => const SettingsPage()},
              home: getHomePage(),
            );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayStyle,
      child: app,
    );
  }
}
