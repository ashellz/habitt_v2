import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/backup/backup_local_options.dart';
import 'package:habitt/widgets/backup/connect_cloud.dart';
import 'package:provider/provider.dart';

class BackupSignedOutSection extends StatefulWidget {
  const BackupSignedOutSection({super.key, required this.onAfterSignIn});

  final VoidCallback onAfterSignIn;

  @override
  State<BackupSignedOutSection> createState() => _BackupSignedOutSectionState();
}

class _BackupSignedOutSectionState extends State<BackupSignedOutSection> {
  bool _signingIn = false;
  bool _connectingICloud = false;

  Future<void> _connect(CloudOption option) async {
    await connectCloud(
      context,
      option,
      onConnecting:
          (on) => setState(() {
            switch (option) {
              case CloudOption.googleDrive:
                _signingIn = on;
              case CloudOption.iCloud:
                _connectingICloud = on;
            }
          }),
    );
    if (mounted) widget.onAfterSignIn();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final showICloud = !kIsWeb && Platform.isIOS;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).padding.bottom + 28,
      ),
      child: Column(
        children: [
          const BackupLocalOptions(),
          const SizedBox(height: 10),
          Container(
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
                GestureDetector(
                  onTap:
                      _signingIn
                          ? null
                          : () => _connect(CloudOption.googleDrive),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    color: Colors.transparent,
                    child: Row(
                      spacing: 12,
                      children: [
                        Text(
                          loc.connectGoogleDrive,
                          style: TextStyle(
                            color: cp.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        if (_signingIn)
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cp.text,
                            ),
                          )
                        else
                          SizedBox(
                            height: 20,
                            width: 20,
                            child: SvgPicture.asset(
                              'assets/images/new-svg/google.svg',
                              colorFilter: ColorFilter.mode(
                                cp.lightGreyText,
                                BlendMode.srcIn,
                              ),
                              fit: BoxFit.contain,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // ─── iCloud (iOS only) ─────────────────────────────────────────
                if (showICloud) ...[
                  Divider(color: cp.border, height: 0),
                  GestureDetector(
                    onTap:
                        _connectingICloud
                            ? null
                            : () => _connect(CloudOption.iCloud),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      color: Colors.transparent,
                      child: Row(
                        spacing: 12,
                        children: [
                          Text(
                            loc.connectICloud,
                            style: TextStyle(
                              color: cp.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          if (_connectingICloud)
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cp.text,
                              ),
                            )
                          else
                            Icon(
                              Icons.apple,
                              color: cp.lightGreyText,
                              size: 22,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
