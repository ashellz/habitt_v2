import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:provider/provider.dart';

/// The account the user is logged in with, or null. Rebuilds [context] when
/// that changes.
User? watchAccount(BuildContext context) {
  final sync = context.watch<HabittSyncProvider?>();
  // not there where Habitt accounts aren't offered on their own
  return sync == null
      ? context.watch<BackupProvider>().accountFromDrive
      : sync.account;
}

/// What the user can be called: the name they typed, and their account's.
({String? own, String? account}) watchNames(BuildContext context) => (
  own: context.watch<ProfileProvider>().name,
  account: cleanProfileName(watchAccount(context)?.displayName),
);
