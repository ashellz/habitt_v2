import 'package:flutter/material.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:habitt/widgets/profile/profile_top_part.dart';
import 'package:provider/provider.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with TickerProviderStateMixin {
  late final StatusOverlayPopupController _statusOverlay;

  @override
  void initState() {
    super.initState();
    _statusOverlay = StatusOverlayPopupController(vsync: this);
  }

  @override
  void dispose() {
    _statusOverlay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();

    return Scaffold(
      backgroundColor: cp.habitBg,
      body: ListView(
        physics: const ClampingScrollPhysics(),
        // room for the floating nav bar (as on the home page), so the last
        // options (Leave feedback, Backup & Sync) can scroll out from under
        // it on short screens or with large text
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 95,
        ),
        children: [
          ProfileTopPart(cp: cp, statusOverlay: _statusOverlay),
          ProfileOptions(cp: cp, statusOverlay: _statusOverlay),
        ],
      ),
    );
  }
}
