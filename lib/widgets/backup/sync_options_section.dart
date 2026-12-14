import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/backup/backup_local_options.dart';
import 'package:habitt/widgets/backup/connect_cloud.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_hero.dart';
import 'package:provider/provider.dart';

/// Backup & Sync while nothing is connected: Habitt Sync on top, the user's
/// own cloud below.
class SyncOptionsSection extends StatefulWidget {
  const SyncOptionsSection({super.key, required this.onAfterSignIn});

  final VoidCallback onAfterSignIn;

  @override
  State<SyncOptionsSection> createState() => _SyncOptionsSectionState();
}

class _SyncOptionsSectionState extends State<SyncOptionsSection> {
  CloudOption? _connecting;

  Future<void> _connect(CloudOption option) async {
    if (_connecting != null) return;
    // connecting swaps this section for the connected one
    final onAfterSignIn = widget.onAfterSignIn;
    await connectCloud(
      context,
      option,
      onConnecting: (on) => setState(() => _connecting = on ? option : null),
    );
    onAfterSignIn();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final iCloud = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    Widget option(CloudOption option) => _CloudCard(
      logo:
          'assets/images/new-svg/${switch (option) {
            CloudOption.googleDrive => 'google-drive',
            CloudOption.iCloud => 'icloud',
          }}.svg',
      name: switch (option) {
        CloudOption.googleDrive => 'Google Drive',
        CloudOption.iCloud => 'iCloud',
      },
      desc: switch (option) {
        CloudOption.googleDrive => loc.backupSavedInDrive,
        CloudOption.iCloud => loc.backupSavedInICloud,
      },
      wide: !iCloud,
      connecting: _connecting == option,
      onTap: () => _connect(option),
    );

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
        if (iCloud)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Expanded(child: option(CloudOption.googleDrive)),
                Expanded(child: option(CloudOption.iCloud)),
              ],
            ),
          )
        else
          option(CloudOption.googleDrive),
        const SizedBox(height: 12),
        const BackupLocalOptions(),
      ],
    );
  }
}

class _CloudCard extends StatelessWidget {
  const _CloudCard({
    required this.logo,
    required this.name,
    required this.desc,
    required this.wide,
    required this.connecting,
    required this.onTap,
  });

  final String logo;
  final String name;
  final String desc;

  /// The only card in its row.
  final bool wide;
  final bool connecting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    final icon = SvgPicture.asset(logo, height: 27);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(
          name,
          style: TextStyle(
            color: cp.text,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(desc, style: TextStyle(color: cp.greyText, fontSize: 14)),
      ],
    );
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: cp.isDark ? cp.border : cp.bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // keeps its size while connecting
          Opacity(
            opacity: connecting ? 0 : 1,
            child: Text(
              loc.backupJustConnect,
              style: TextStyle(
                color: cp.text,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (connecting)
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: cp.text),
            ),
        ],
      ),
    );

    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(
            color: cp.field,
            shape: RoundedRectangleBorder(
              side: BorderSide(width: 1, color: cp.border),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          child:
              wide
                  ? Row(
                    spacing: 12,
                    children: [icon, Expanded(child: texts), pill],
                  )
                  : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      icon,
                      const SizedBox(height: 12),
                      texts,
                      const Spacer(),
                      const SizedBox(height: 12),
                      pill,
                    ],
                  ),
        ),
      ),
    );
  }
}
