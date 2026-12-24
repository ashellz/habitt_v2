import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_sync/habitt_key_bundle.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_linked.dart';
import 'package:habitt/widgets/habitt_sync/pairing_sheets.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:provider/provider.dart';

/// Opens Habitt Sync: Habitt Plus and the login page first where they are
/// missing. Only starting with it needs Plus: a set up account stays reachable,
/// to turn it off or delete it.
Future<void> openHabittSync(BuildContext context) async {
  final sync = context.read<HabittSyncProvider>();
  final wasSignedOut = sync.stage == HabittSyncStage.signedOut;
  if ((wasSignedOut || sync.stage == HabittSyncStage.noVault) &&
      !await openPaywall(context, PaywallReason.sync)) {
    return;
  }
  if (!context.mounted) return;
  // the paywall can log in as well
  if (HabittAccountPage.isNeeded(sync) &&
      !await HabittAccountPage.open(context)) {
    return;
  }
  if (!context.mounted) return;
  // a second iPhone gets the key from iCloud and is ready right away
  if (wasSignedOut && sync.stage == HabittSyncStage.ready) return;
  await showHabittSyncSheet<void>(context, const HabittSyncSheet());
}

/// Habitt Sync from a signed-in account to a linked device, one step at a time:
/// what it shows follows [HabittSyncProvider.stage]. Closes once it's linked.
class HabittSyncSheet extends StatefulWidget {
  const HabittSyncSheet({super.key});

  @override
  State<HabittSyncSheet> createState() => _HabittSyncSheetState();
}

class _HabittSyncSheetState extends State<HabittSyncSheet>
    with TickerProviderStateMixin {
  late final _overlay = StatusOverlayPopupController(vsync: this);
  late final HabittSyncProvider _sync = context.read<HabittSyncProvider>();

  /// Also set when this device was linked already: then the sheet stays open.
  bool _closing = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _closing = _sync.stage == HabittSyncStage.ready;
    _sync.addListener(_closeWhenReady);
  }

  @override
  void dispose() {
    _sync.removeListener(_closeWhenReady);
    _overlay.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final loc = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await action();
    } catch (e) {
      error = habittSyncErrorText(loc, e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  // --- Getting the key onto this device ------------------------------------

  /// The new keys while nobody confirmed their Recovery Code yet.
  late final HabittKeyBundle _newKeys = _sync.prepareVault();
  bool _settingUp = false;

  /// The Recovery Code stays on screen until this is through and then closes
  /// the sheet itself.
  Future<void> _setUp() async {
    _settingUp = _closing = true;
    try {
      await _sync.createVault(_newKeys);
    } catch (_) {
      _closing = false;
      if (mounted) setState(() => _settingUp = false);
      rethrow;
    }
  }

  Future<void> _useRecoveryCode() async {
    await showDialogSheet<bool>(
      context: context,
      builder: (_) => const EnterRecoveryCodeDialog(),
    );
    _closeWhenReady();
  }

  /// The Backup & Sync screen shows the linked state, so there is nothing left
  /// to do here.
  void _closeWhenReady() {
    if (_closing || !mounted || _sync.stage != HabittSyncStage.ready) return;
    // another sheet or dialog is still open on top
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _closing = true;
    Navigator.pop(context);
  }

  /// After deleting the account there is nobody to log in as: back to the
  /// Backup & Sync screen instead of this sheet's login prompt.
  void _closeAfterDelete() {
    if (!mounted) return;
    _closing = true;
    Navigator.pop(context);
  }

  Future<void> _startOver() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    final confirmed = await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.habittSyncStartOver,
            desc: loc.habittSyncStartOverDesc,
            confirmLabel: loc.habittSyncStartOver,
            destructive: true,
            onConfirm: (_) async {},
          ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      final bundle = await sync.prepareReset();
      if (!mounted) return;
      await showHabittSyncSheet<bool>(
        context,
        SaveRecoveryCodeSheet(
          code: bundle.recoveryCode!,
          onSaved: () => sync.resetVault(bundle),
        ),
      );
      _closeWhenReady();
    });
  }

  // --- Layout --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final sync = context.watch<HabittSyncProvider>();
    final needsKey = sync.stage == HabittSyncStage.needsKey;

    // A new account has nothing to choose: straight to its Recovery Code.
    if (_settingUp || sync.stage == HabittSyncStage.noVault) {
      return SaveRecoveryCodeSheet(
        code: _newKeys.recoveryCode!,
        onSaved: _setUp,
      );
    }

    return HabittSyncFrame(
      title: needsKey ? loc.habittSyncUnlockTitle : loc.habittSyncTitle,
      desc: switch (sync.stage) {
        HabittSyncStage.signedOut => loc.habittSyncDesc,
        HabittSyncStage.needsKey when sync.keysReplaced =>
          loc.habittSyncKeysReplaced,
        HabittSyncStage.ready => sync.email,
        _ => null,
      },
      children: [
        HabittSyncError(_error),
        ...needsKey
            ? _unlockOptions(cp, loc)
            : switch (sync.stage) {
              HabittSyncStage.signedOut => _signedOut(loc, sync),
              HabittSyncStage.ready => [
                HabittSyncLinkedOptions(
                  overlay: _overlay,
                  onAccountDeleted: _closeAfterDelete,
                ),
              ],
              HabittSyncStage.error => [
                HabittSyncError(loc.habittSyncErrorNetwork),
                NewDefaultButton.primary(
                  label: loc.habittSyncTryAgain,
                  onPressed: sync.refresh,
                ),
              ],
              _ => [
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: CircularProgressIndicator(color: cp.main),
                  ),
                ),
              ],
            },
        if (needsKey) ...[
          const SizedBox(height: 24),
          HabittSyncCard(
            rows: [
              ProfileOption(
                cp: cp,
                text: loc.habittSyncUseOtherAccount,
                onTap: () => _run(sync.disconnect),
              ),
              ProfileOption(
                cp: cp,
                text: loc.deleteAccount,
                onTap: () async {
                  if (await deleteHabittAccount(context, _overlay)) {
                    _closeAfterDelete();
                  }
                },
                textColor: cp.fail,
                arrowColor: cp.fail,
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// The account already signed in for Drive backup, or the way to the login
  /// page after signing out with this sheet open.
  List<Widget> _signedOut(AppLocalizations loc, HabittSyncProvider sync) => [
    if (sync.existingAccount == null)
      NewDefaultButton.primary(
        label: loc.habittSyncLogIn,
        onPressed: () => HabittAccountPage.open(context),
      )
    else ...[
      NewDefaultButton.primary(
        label: loc.habittSyncContinueAs(sync.email ?? ''),
        isLoading: _busy,
        onPressed: () => _run(sync.continueWithExistingAccount),
      ),
      if (!sync.driveConnected)
        HabittSyncLink(
          label: loc.habittSyncUseOtherAccount,
          onTap: () => _run(sync.auth.signOut),
        ),
    ],
  ];

  List<Widget> _unlockOptions(ColorProvider cp, AppLocalizations loc) => [
    const LinkThisDevice(),
    const SizedBox(height: 24),
    HabittSyncCard(
      rows: [
        ProfileOption(
          cp: cp,
          text: loc.habittSyncUseRecoveryCode,
          onTap: _useRecoveryCode,
        ),
        ProfileOption(
          cp: cp,
          text: loc.habittSyncHaveNeither,
          isLoading: _busy,
          onTap: _startOver,
        ),
      ],
    ),
  ];
}
