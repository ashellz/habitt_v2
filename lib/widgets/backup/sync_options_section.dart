import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/backup/backup_local_options.dart';
import 'package:habitt/widgets/backup/cloud_options.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_hero.dart';
import 'package:provider/provider.dart';

/// Backup & Sync while nothing is connected: Habitt Sync on top, the user's
/// own cloud below.
class SyncOptionsSection extends StatelessWidget {
  const SyncOptionsSection({super.key, required this.onAfterSignIn});

  final VoidCallback onAfterSignIn;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HabittSyncHero(),
        const SizedBox(height: 20),
        Text(
          loc.backupOwnCloud,
          style: TextStyle(color: cp.greyText, fontSize: 14),
        ),
        const SizedBox(height: 12),
        CloudOptions(onDone: onAfterSignIn),
        const SizedBox(height: 12),
        const BackupLocalOptions(),
      ],
    );
  }
}
