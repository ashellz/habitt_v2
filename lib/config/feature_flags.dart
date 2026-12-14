/// Compile-time feature flags.
///
/// Habitt Sync (end-to-end encrypted sync on Firebase, in development, see
/// openspec/changes/add-habitt-sync). Off by default: nothing of it is shown,
/// initialised or contacted. Turn it on for a test build with
/// `--dart-define=HABITT_SYNC=true`.
const bool kHabittSyncEnabled = bool.fromEnvironment('HABITT_SYNC');
