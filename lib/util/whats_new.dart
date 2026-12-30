/// Turn it off in the first release whose news the popup no longer describes.
const bool kWhatsNewEnabled = true;

/// The release whose "What's new" popup the app carries. Stored as the user's
/// `lastSeenVersion` once the popup is closed, so it shows once, and at the end
/// of onboarding, so new users never see it. Bump it (and the popup's content)
/// when a later release gets its own.
const String kWhatsNewVersion = '2.8.0';

/// Whether the user hasn't seen the popup for [currentVersion] yet.
bool shouldShowWhatsNew({
  required String? lastSeenVersion,
  String currentVersion = kWhatsNewVersion,
}) => lastSeenVersion != currentVersion;

/// Which text the Habitt Plus screen has.
enum WhatsNewVariant {
  /// Without Plus.
  offer,

  /// Without Plus, but syncing for free until `config/sync.freeUntil`.
  offerSyncing,

  /// With Plus, at first mostly supporters from before it existed.
  thanks,
}

WhatsNewVariant whatsNewVariant({
  required bool hasPlus,
  required bool syncing,
  required bool syncEnded,
}) {
  if (hasPlus) return WhatsNewVariant.thanks;
  // once it has ended, its own dialog explains it
  return syncing && !syncEnded
      ? WhatsNewVariant.offerSyncing
      : WhatsNewVariant.offer;
}
