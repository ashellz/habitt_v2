import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/pairing_sheets.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:provider/provider.dart';

/// Opens Habitt Sync: the login page first when nobody is signed in.
Future<void> openHabittSync(BuildContext context) async {
  if (HabittAccountPage.isNeeded(context.read<HabittSyncProvider>()) &&
      !await HabittAccountPage.open(context)) {
    return;
  }
  if (!context.mounted) return;
  await showHabittSyncSheet<void>(context, const HabittSyncSheet());
}

/// Habitt Sync from a signed-in account to a linked device, one step at a time: what it
/// shows follows [HabittSyncProvider.stage].
class HabittSyncSheet extends StatefulWidget {
  const HabittSyncSheet({super.key});

  @override
  State<HabittSyncSheet> createState() => _HabittSyncSheetState();
}

class _HabittSyncSheetState extends State<HabittSyncSheet>
    with TickerProviderStateMixin {
  late final _overlay = StatusOverlayPopupController(vsync: this);
  bool _busy = false;
  String? _error;

  HabittSyncProvider get _sync => context.read<HabittSyncProvider>();

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  void _toast(String title) {
    if (!mounted) return;
    _overlay.show(
      context: context,
      cp: context.read<ColorProvider>(),
      title: title,
      isError: false,
    );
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

  Future<void> _setUp() async {
    final sync = _sync;
    final bundle = sync.prepareVault();
    await showHabittSyncSheet<bool>(
      context,
      SaveRecoveryCodeSheet(
        code: bundle.recoveryCode!,
        onSaved: () => sync.createVault(bundle),
      ),
    );
  }

  Future<void> _linkThisDevice() async {
    final linked = await showHabittSyncSheet<bool>(
      context,
      const LinkThisDeviceSheet(),
    );
    if (linked == true) _unlocked();
  }

  Future<void> _useRecoveryCode() async {
    final unlocked = await showDialogSheet<bool>(
      context: context,
      builder: (_) => const EnterRecoveryCodeDialog(),
    );
    if (unlocked == true) _unlocked();
  }

  void _unlocked() {
    if (!mounted) return;
    _toast(AppLocalizations.of(context)!.habittSyncLinkedDone);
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
      final done = await showHabittSyncSheet<bool>(
        context,
        SaveRecoveryCodeSheet(
          code: bundle.recoveryCode!,
          onSaved: () => sync.resetVault(bundle),
        ),
      );
      if (done == true) _unlocked();
    });
  }

  // --- A linked device -----------------------------------------------------

  Future<void> _linkAnother() async {
    final loc = AppLocalizations.of(context)!;
    final linked = await showHabittSyncSheet<bool>(
      context,
      const LinkAnotherDeviceSheet(),
    );
    if (linked == true) _toast(loc.habittSyncLinkedDone);
  }

  // --- Leaving -------------------------------------------------------------

  Future<void> _disconnect() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.habittSyncDisconnect,
            desc: loc.habittSyncDisconnectDesc,
            confirmLabel: loc.confirm,
            onConfirm: (_) => sync.disconnect(),
          ),
    );
  }

  Future<void> _deleteAccount() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    final backup = context.read<BackupProvider>();
    final withPassword = sync.auth.reauthMethod == HabittSignInMethod.email;
    final deleted = await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => HabittSyncConfirmDialog(
            title: loc.deleteAccount,
            desc: [
              loc.habittSyncDeleteDesc,
              if (sync.driveConnected) loc.habittSyncDeleteDescDrive,
              if (!withPassword) loc.habittSyncSignInAgain,
            ].join('\n\n'),
            confirmLabel: loc.delete,
            destructive: true,
            askPassword: withPassword,
            onConfirm:
                (password) => sync.deleteAccount(
                  password: withPassword ? password : null,
                  disconnectDrive: backup.signOut,
                ),
          ),
    );
    if (deleted == true) _toast(loc.accountDeletedSuccessfully);
  }

  // --- Layout --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final sync = context.watch<HabittSyncProvider>();
    final needsKey = sync.stage == HabittSyncStage.needsKey;

    return HabittSyncFrame(
      title: needsKey ? loc.habittSyncUnlockTitle : loc.habittSyncTitle,
      desc: switch (sync.stage) {
        HabittSyncStage.signedOut ||
        HabittSyncStage.verifyEmail => loc.habittSyncDesc,
        HabittSyncStage.noVault => loc.habittSyncSetUpDesc,
        HabittSyncStage.needsKey when sync.keysReplaced =>
          loc.habittSyncKeysReplaced,
        HabittSyncStage.needsKey => loc.habittSyncUnlockDesc,
        _ => null,
      },
      children: [
        HabittSyncError(_error),
        ...needsKey
            ? _unlockOptions(cp, loc)
            : switch (sync.stage) {
              HabittSyncStage.signedOut => _signedOut(loc, sync),
              HabittSyncStage.verifyEmail => [
                NewDefaultButton.primary(
                  label: loc.habittSyncVerifyTitle,
                  onPressed: () => HabittAccountPage.open(context),
                ),
              ],
              HabittSyncStage.noVault => [
                NewDefaultButton.primary(
                  label: loc.habittSyncSetUp,
                  onPressed: _setUp,
                ),
              ],
              HabittSyncStage.ready => _ready(cp, loc, sync),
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
        if (const {
          HabittSyncStage.noVault,
          HabittSyncStage.needsKey,
          HabittSyncStage.ready,
        }.contains(sync.stage)) ...[
          const SizedBox(height: 24),
          HabittSyncCard(
            rows: [
              if (sync.stage == HabittSyncStage.ready)
                ProfileOption(
                  cp: cp,
                  text: loc.habittSyncDisconnect,
                  onTap: _disconnect,
                )
              else
                ProfileOption(
                  cp: cp,
                  text: loc.habittSyncUseOtherAccount,
                  onTap: () => _run(sync.disconnect),
                ),
              ProfileOption(
                cp: cp,
                text: loc.deleteAccount,
                onTap: _deleteAccount,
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
    HabittSyncCard(
      rows: [
        ProfileOption(
          cp: cp,
          text: loc.habittSyncLinkThis,
          onTap: _linkThisDevice,
        ),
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

  List<Widget> _ready(
    ColorProvider cp,
    AppLocalizations loc,
    HabittSyncProvider sync,
  ) {
    return [
      Text(
        [loc.habittSyncThisDeviceLinked, sync.email ?? ''].join('\n').trim(),
        style: TextStyle(color: cp.greyText, fontSize: 14, height: 1.5),
      ),
      const SizedBox(height: 20),
      HabittSyncCard(
        rows: [
          ProfileOption(
            cp: cp,
            text: loc.habittSyncLinkAnother,
            svgPath: 'assets/images/new-svg/plus.svg',
            onTap: _linkAnother,
          ),
          ProfileOption(
            cp: cp,
            text: loc.habittSyncRecoveryCode,
            svgPath: 'assets/images/new-svg/restore.svg',
            onTap:
                () =>
                    showHabittSyncSheet(context, const ViewRecoveryCodeSheet()),
          ),
        ],
      ),
    ];
  }
}
