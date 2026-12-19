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
