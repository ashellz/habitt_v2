/// Lets the goal check-in wait for a sync, but never for long: what was
/// answered on another device a minute ago isn't asked again, and without a
/// connection it still shows.
class OpeningSyncWait {
  static const Duration limit = Duration(seconds: 10);

  DateTime? _since;

  /// Whether to look again later. [opened]: when the app was last opened, from
  /// when a new wait counts.
  bool holds({
    required bool syncing,
    required DateTime opened,
    required DateTime now,
  }) {
    if (!syncing) {
      _since = null;
      return false;
    }
    final since = _since;
    if (since == null || since.isBefore(opened) || since.isAfter(now)) {
      _since = now;
      return true;
    }
    return now.difference(since) < limit;
  }
}
