import 'package:flutter/foundation.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';

/// Logs the user out: Habitt Sync and Drive backup stop on this device, then
/// the session ends, also when one of them fails or there is no connection.
/// Habits, name and photo stay, and so do the backups in the cloud. iCloud
/// doesn't use the account and is left alone.
///
/// [sync] is null where Habitt accounts aren't offered on their own.
Future<void> logOut({
  required HabittSyncProvider? sync,
  required BackupProvider backup,
  HabittAuthService? auth,
}) async {
  // while still authorised, so this device leaves the account's list
  if (sync != null) await _step('Habitt Sync', sync.disconnect);
  await _step('Drive', backup.disconnectDrive);
  await _step('session', (sync?.auth ?? auth ?? HabittAuthService()).signOut);
  if (sync != null) await _step('refresh', sync.refresh);
}

/// Deletes the account and everything stored for it on our servers, then logs
/// out here. Throws [HabittAuthException] when it was cancelled or failed, and
/// then nothing has changed. Local data and the user's own Drive and iCloud
/// files stay.
Future<void> deleteAccount({
  required HabittSyncProvider sync,
  required BackupProvider backup,
  String? password,
}) async {
  await sync.deleteAccount(password: password);
  await _step('Drive', backup.disconnectDrive);
}

/// The account was deleted on another device: logs out here as well.
Future<void> logOutIfDeletedElsewhere({
  required HabittSyncProvider? sync,
  required BackupProvider backup,
  HabittAuthService? auth,
}) async {
  // restoring Drive must not overlap with disconnecting it
  await backup.initializationDone;
  final service = sync?.auth ?? auth ?? HabittAuthService();
  if (!await service.isDeletedElsewhere()) return;
  await logOut(sync: sync, backup: backup, auth: service);
}

Future<void> _step(String name, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    debugPrint('[ACCOUNT] $name: ${e.runtimeType}');
  }
}

/// With no sync option on, the user's name is stored with their account, so
/// their other devices can show it. Best effort: without a connection it only
/// stays here.
Future<void> nameAccount(
  String name, {
  required HabittSyncProvider? sync,
  required BackupProvider backup,
  HabittAuthService? auth,
}) async {
  final account = sync == null ? backup.accountFromDrive : sync.account;
  if (account == null || backup.isCloudConnected || backup.isHabittSyncActive) {
    return;
  }
  await _step(
    'name',
    () => (sync?.auth ?? auth ?? HabittAuthService()).setName(name),
  );
}
