/// Compile-time feature flags.
///
/// Habitt Sync (end-to-end encrypted sync on Firebase, see
/// openspec/changes/add-habitt-sync). On in every build, including plain
/// Xcode archives and Codemagic. Turn it off for a build with
/// `--dart-define=HABITT_SYNC=false`.
const bool kHabittSyncEnabled = bool.fromEnvironment('HABITT_SYNC', defaultValue: true);
