import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:habitt/widgets/sheets/import_from_apps_sheet.dart';
import 'package:habitt/widgets/sheets/local_backup_sheet.dart';
import 'package:provider/provider.dart';
import 'package:tinycolor2/tinycolor2.dart';

/// "Local Backups" and "Import from other apps", on every state of the
/// Backup & Sync screen.
class BackupLocalOptions extends StatelessWidget {
  const BackupLocalOptions({super.key});

  void _open(BuildContext context, Widget sheet) {
    final cp = context.read<ColorProvider>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cp.isDark ? cp.habitBg : cp.bg,
      barrierColor: cp.greyText.darken().withValues(alpha: 0.3),
      isScrollControlled: true,
      builder: (_) => sheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: ShapeDecoration(
        color: cp.field,
        shape: RoundedRectangleBorder(
          side: BorderSide(width: 1, color: cp.border),
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Column(
        children: [
          ProfileOption(
            cp: cp,
            text: loc.localBackups,
            svgPath: 'assets/images/new-svg/local-backup.svg',
            onTap: () => _open(context, const LocalBackupSheet()),
          ),
          Divider(color: cp.border, height: 0),
          ProfileOption(
            cp: cp,
            text: loc.importFromOtherApps,
            svgPath: 'assets/images/new-svg/import-apps.svg',
            onTap: () => _open(context, const ImportFromAppsSheet()),
          ),
        ],
      ),
    );
  }
}
