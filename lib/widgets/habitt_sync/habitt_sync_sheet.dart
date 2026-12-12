import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/util/status_overlay_popup.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/dialogs/pin_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_confirm_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_sign_in.dart';
import 'package:habitt/widgets/habitt_sync/pairing_sheets.dart';
import 'package:habitt/widgets/habitt_sync/recovery_code_sheet.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:provider/provider.dart';

/// Habitt Sync from sign-in to a linked device, one step at a time: what it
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
  bool _forgotPin = false;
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
    setState(() => _forgotPin = false);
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

  Future<void> _unlockWithPin() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => PinDialog(
            title: loc.habittSyncUnlockTitle,
            desc: loc.habittSyncPinUnlockDesc,
            buttonLabel: loc.unlockAction,
            onConfirm: sync.unlockWithPin,
          ),
    );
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

  Future<void> _setPin() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    if (sync.hasPin) {
      final checked = await showDialogSheet<bool>(
        context: context,
        builder:
            (_) => PinDialog(
              title: loc.changePin,
              desc: loc.habittSyncPinUnlockDesc,
              buttonLabel: loc.habittSyncContinue,
              onConfirm: sync.checkPin,
            ),
      );
      if (checked != true || !mounted) return;
    }
    final set = await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => PinDialog(
            title: loc.setPin,
            desc: loc.habittSyncPinDesc,
            buttonLabel: loc.save,
            onConfirm: (pin) async {
              await sync.setPin(pin);
              return true;
            },
          ),
    );
    if (set == true) _toast(loc.pinSetSuccess);
  }

  Future<void> _removePin() async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    final removed = await showDialogSheet<bool>(
      context: context,
      builder:
          (_) => PinDialog(
            title: loc.removePin,
            desc: loc.habittSyncPinUnlockDesc,
            buttonLabel: loc.removePin,
            onConfirm: sync.removePin,
          ),
    );
    if (removed == true) _toast(loc.pinRemovedSuccess);
  }

  Future<void> _addMethod(HabittSignInMethod method) async {
    final loc = AppLocalizations.of(context)!;
    final sync = _sync;
    if (method == HabittSignInMethod.email) {
      final added = await showDialogSheet<bool>(
        context: context,
        builder:
            (_) => HabittSyncConfirmDialog(
              title: loc.habittSyncAddPassword,
              desc: loc.habittSyncAddPasswordDesc(sync.email ?? ''),
              confirmLabel: loc.save,
              askPassword: true,
              onConfirm: (password) => sync.link(method, password: password),
            ),
      );
      if (added == true) _toast(loc.habittSyncMethodAdded);
      return;
    }
    await _run(() async {
      await sync.link(method);
      _toast(loc.habittSyncMethodAdded);
    });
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
    final needsKey =
        sync.stage == HabittSyncStage.needsKey ||
        (sync.stage == HabittSyncStage.locked && _forgotPin);

    return HabittSyncFrame(
      title: needsKey ? loc.habittSyncUnlockTitle : loc.habittSyncTitle,
      desc: switch (sync.stage) {
        HabittSyncStage.signedOut => loc.habittSyncDesc,
        HabittSyncStage.verifyEmail => loc.habittSyncVerifyDesc(
          sync.email ?? '',
        ),
        HabittSyncStage.noVault => loc.habittSyncSetUpDesc,
        HabittSyncStage.needsKey when sync.keysReplaced =>
          loc.habittSyncKeysReplaced,
        _ when needsKey => loc.habittSyncUnlockDesc,
        HabittSyncStage.locked => loc.habittSyncPinUnlockDesc,
        _ => null,
      },
      children: [
        HabittSyncError(_error),
        ...needsKey
            ? _unlockOptions(cp, loc)
            : switch (sync.stage) {
              HabittSyncStage.signedOut => const [HabittSyncSignIn()],
              HabittSyncStage.verifyEmail => _verifyEmail(loc),
              HabittSyncStage.noVault => [
                NewDefaultButton.primary(
                  label: loc.habittSyncSetUp,
                  onPressed: _setUp,
                ),
              ],
              HabittSyncStage.locked => [
                NewDefaultButton.primary(
                  label: loc.unlockAction,
                  onPressed: _unlockWithPin,
                ),
                HabittSyncLink(
                  label: loc.habittSyncForgotPin,
                  onTap: () => setState(() => _forgotPin = true),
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
          HabittSyncStage.locked,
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

  List<Widget> _verifyEmail(AppLocalizations loc) => [
    NewDefaultButton.primary(
      label: loc.habittSyncVerifyDone,
      isLoading: _busy,
      onPressed:
          () => _run(() async {
            if (await _sync.checkEmailVerified() || !mounted) return;
            _overlay.show(
              context: context,
              cp: context.read<ColorProvider>(),
              title: loc.habittSyncVerifyNotYet,
              isError: true,
            );
          }),
    ),
    HabittSyncLink(
      label: loc.habittSyncVerifyResend,
      onTap:
          () => _run(() async {
            await _sync.auth.sendEmailVerification();
            _toast(loc.habittSyncEmailSent);
          }),
    ),
    HabittSyncLink(
      label: loc.habittSyncUseOtherAccount,
      onTap: () => _run(_sync.disconnect),
    ),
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
    final missing = HabittSignInMethod.values.toSet().difference(
      sync.auth.linkedMethods,
    );
    // an account without an address (hidden by Apple) can't have a password
    if (sync.email == null) missing.remove(HabittSignInMethod.email);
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
          ProfileOption(
            cp: cp,
            text: sync.hasPin ? loc.changePin : loc.setPin,
            svgPath: 'assets/images/new-svg/pin.svg',
            onTap: _setPin,
          ),
          if (sync.hasPin)
            ProfileOption(cp: cp, text: loc.removePin, onTap: _removePin),
        ],
      ),
      if (missing.isNotEmpty) ...[
        const SizedBox(height: 12),
        HabittSyncCard(
          rows: [
            for (final method in missing)
              ProfileOption(
                cp: cp,
                text: switch (method) {
                  HabittSignInMethod.google => loc.habittSyncAddGoogle,
                  HabittSignInMethod.apple => loc.habittSyncAddApple,
                  HabittSignInMethod.email => loc.habittSyncAddPassword,
                },
                onTap: () => _addMethod(method),
              ),
          ],
        ),
      ],
    ];
  }
}
