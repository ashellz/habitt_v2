import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_ended_dialog.dart';
import 'package:habitt/util/time_ago.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sheet.dart';
import 'package:habitt/widgets/habitt_sync/keep_data_dialog.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

const _mark = 'assets/images/new-svg/habitt-sync.svg';

/// The big card that offers Habitt Sync, and leads on when it isn't finished
/// being set up.
class HabittSyncHero extends StatelessWidget {
  const HabittSyncHero({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final sync = context.watch<HabittSyncProvider>();
    final signedOut = sync.stage == HabittSyncStage.signedOut;
    void open() =>
        sync.stage == HabittSyncStage.error
            ? sync.refresh()
            : openHabittSync(context);

    return _GradientCard(
      markSize: 250,
      markTop: -34,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: _Logo(size: 52, mark: 33),
          ),
          const SizedBox(height: 44),
          Text(
            loc.habittSyncTitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            loc.habittSyncTagline,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          const SizedBox(height: 16),
          NewDefaultButton(
            height: 48,
            isGradient: false,
            color: Colors.white,
            textColor: const Color(0xFF0C0C0C),
            textStyle: const TextStyle(
              color: Color(0xFF0C0C0C),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            label: switch (sync.stage) {
              HabittSyncStage.noVault => loc.habittSyncSetUp,
              HabittSyncStage.needsKey => loc.habittSyncUnlockTitle,
              HabittSyncStage.error => loc.habittSyncTryAgain,
              _ => loc.getStarted,
            },
            onPressed: open,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              SvgPicture.asset(
                'assets/images/new-svg/profile.svg',
                width: 16,
                height: 16,
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
              ),
              Flexible(
                child: Text(
                  signedOut
                      ? loc.habittSyncAccountNeeded
                      : sync.email ?? loc.habittSyncAccount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The smaller card: Habitt Sync's state once it's on, or the way to it
/// ([onTap]) while Drive or iCloud is connected.
class HabittSyncStatusCard extends StatelessWidget {
  const HabittSyncStatusCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final sync = context.watch<HabittSyncProvider>();
    final signedOut = sync.stage == HabittSyncStage.signedOut;
    final backup = context.watch<BackupProvider>();
    final on = backup.isHabittSyncActive;

    return _GradientCard(
      markSize: 210,
      markTop: -30,
      onTap:
          // with Plus it only has to be tried again
          on && backup.habittSyncEnded && !BillingService.hasPlus
              ? () => showHabittSyncEndedDialog(context)
              : on && backup.keepQuestion != null
              ? () => askWhichDataToKeep(context)
              : on &&
                  (backup.habittSyncEnded ||
                      backup.syncState == SyncState.error)
              ? backup.performSync
              : onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 10,
            children: [
              const _Logo(size: 34, mark: 22),
              Expanded(
                child: Text(
                  loc.habittSyncTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (onTap != null)
                RotatedBox(
                  quarterTurns: 2,
                  child: SvgPicture.asset(
                    'assets/images/new-svg/back.svg',
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            switch (sync.stage) {
              HabittSyncStage.ready => _syncStatus(loc, backup),
              HabittSyncStage.needsKey => loc.habittSyncUnlockTitle,
              HabittSyncStage.loading => '',
              _ => loc.habittSyncTagline,
            },
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (!signedOut) ...[
            const SizedBox(height: 4),
            Text(
              sync.email ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
          if (backup.habittSyncFreeUntil case final until?) ...[
            const SizedBox(height: 4),
            Text(
              loc.habittSyncFreeUntil(
                DateFormat.yMMMd(loc.localeName).format(until),
              ),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

String _syncStatus(AppLocalizations loc, BackupProvider backup) {
  // Drive or iCloud is the one that's on
  if (backup.isCloudConnected) return loc.habittSyncTagline;
  if (backup.habittSyncEnded) return loc.habittSyncEnded;
  if (backup.keepQuestion != null) return loc.habittSyncChooseData;
  final last = backup.isHabittSyncActive ? backup.lastSyncTime : null;
  if (backup.syncState == SyncState.error) {
    return last == null
        ? loc.habittSyncNotSynced
        : loc.lastSynced(timeAgo(last, loc));
  }
  // A short sync of a few changes isn't worth a flicker.
  return last == null ? loc.syncOverlayTitleSyncing : loc.habittSyncUpToDate;
}

/// The Habitt logo gradient, darker towards the bottom, with the sync mark cut
/// off at the edge. The same in light and dark mode.
class _GradientCard extends StatelessWidget {
  const _GradientCard({
    required this.markSize,
    required this.markTop,
    required this.child,
    this.onTap,
  });

  final double markSize;
  final double markTop;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            // a little beyond the corners
            begin: Alignment(-1.22, -1.22),
            end: Alignment(1.24, 1.24),
            colors: [Color(0xFF1473E1), Color(0xFF0184C0), Color(0xFF00D683)],
            stops: [0, 0.38, 1],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00033282), Color(0x75033282)],
                    stops: [0.3, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -62,
              top: markTop,
              child: ExcludeSemantics(
                child: SvgPicture.asset(
                  _mark,
                  width: markSize,
                  height: markSize,
                  colorFilter: const ColorFilter.mode(
                    Color(0x3DFFFFFF),
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.size, required this.mark});

  final double size;
  final double mark;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: SvgPicture.asset(_mark, width: mark, height: mark),
  );
}
