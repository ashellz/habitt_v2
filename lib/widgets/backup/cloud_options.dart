import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/backup/connect_cloud.dart';
import 'package:provider/provider.dart';

/// The user's own clouds to connect: Google Drive, and iCloud on iPhones.
class CloudOptions extends StatefulWidget {
  const CloudOptions({super.key, required this.onDone});

  /// After connecting, whether it worked or not.
  final VoidCallback onDone;

  @override
  State<CloudOptions> createState() => _CloudOptionsState();
}

class _CloudOptionsState extends State<CloudOptions> {
  CloudOption? _connecting;

  Future<void> _connect(CloudOption option) async {
    if (_connecting != null) return;
    // connecting can take this widget away
    final onDone = widget.onDone;
    await connectCloud(
      context,
      option,
      onConnecting: (on) => setState(() => _connecting = on ? option : null),
    );
    onDone();
  }

  @override
  Widget build(BuildContext context) {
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

    if (!iCloud) return option(CloudOption.googleDrive);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Expanded(child: option(CloudOption.googleDrive)),
          Expanded(child: option(CloudOption.iCloud)),
        ],
      ),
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
