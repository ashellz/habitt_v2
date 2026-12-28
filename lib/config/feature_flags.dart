import 'package:flutter/foundation.dart';

/// Compile-time feature flags.
///
/// Habitt Sync (end-to-end encrypted sync on Firebase, see
/// openspec/changes/add-habitt-sync). On in every build, including plain
/// Xcode archives and Codemagic, except on the web, where it can't sync yet
/// (task 2.18). Turn it off for a build with `--dart-define=HABITT_SYNC=false`:
/// then nothing of it is shown, initialised or contacted.
const bool kHabittSyncEnabled =
    !kIsWeb && bool.fromEnvironment('HABITT_SYNC', defaultValue: true);

/// Advanced stats (Insights: recaps, connections, forecast, bounce-back), see
/// docs/advanced_stats.md. On in every build, including plain Xcode archives
/// and Codemagic. Turn it off for a build with
/// `--dart-define=ADVANCED_STATS=false`: then nothing of it is calculated,
/// registered or shown.
const bool kAdvancedStatsEnabled =
    bool.fromEnvironment('ADVANCED_STATS', defaultValue: true);

/// The weekly focus and the reminder after a miss, both part of Insights, see
/// docs/advanced_stats.md. Off until the user's decisions about them sync
/// between devices (openspec/changes/insights-weekly-focus, design D6). Turn it
/// on for a build with `--dart-define=WEEKLY_FOCUS=true`.
const bool kWeeklyFocusEnabled =
    kAdvancedStatsEnabled && bool.fromEnvironment('WEEKLY_FOCUS');

/// Treats the user as having Habitt Plus, to look at the Plus screens before
/// the subscription exists: `--dart-define=PREVIEW_PLUS=true`. Never in a
/// release build.
const bool kPreviewPlus =
    !kReleaseMode && bool.fromEnvironment('PREVIEW_PLUS');
