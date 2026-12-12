import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:habitt/widgets/profile/profile_options.dart';
import 'package:provider/provider.dart';

/// Google, Apple or email. When Drive backup is already signed in, Habitt Sync
/// continues with that account: the app has one session for both.
class HabittSyncSignIn extends StatefulWidget {
  const HabittSyncSignIn({super.key});

  @override
  State<HabittSyncSignIn> createState() => _HabittSyncSignInState();
}

class _HabittSyncSignInState extends State<HabittSyncSignIn> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _emailForm = false;
  bool _newAccount = false;

  /// What's running: a sign-in method, or null for the existing account.
  (HabittSignInMethod?,)? _busy;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(
    HabittSignInMethod? method,
    Future<void> Function(HabittSyncProvider sync) action,
  ) async {
    if (_busy != null) return;
    final loc = AppLocalizations.of(context)!;
    setState(() {
      _busy = (method,);
      _error = _info = null;
    });
    String? error;
    try {
      await action(context.read<HabittSyncProvider>());
    } catch (e) {
      error = habittSyncErrorText(loc, e);
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = error;
    });
  }

  void _submitEmail() => _run(HabittSignInMethod.email, (sync) async {
    final language = Localizations.localeOf(context).languageCode;
    if (_newAccount) await sync.auth.setLanguage(language);
    await sync.signIn(
      (auth) =>
          _newAccount
              ? auth.createEmailAccount(_email.text, _password.text)
              : auth.signInWithEmail(_email.text, _password.text),
    );
  });

  void _forgotPassword() => _run(HabittSignInMethod.email, (sync) async {
    final loc = AppLocalizations.of(context)!;
    await sync.auth.setLanguage(Localizations.localeOf(context).languageCode);
    await sync.auth.sendPasswordReset(_email.text);
    if (mounted) setState(() => _info = loc.habittSyncResetSent);
  });

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<HabittSyncProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HabittSyncError(_error),
        if (sync.existingAccount != null)
          ..._existingAccount(sync)
        else if (_emailForm)
          ..._emailFields()
        else
          _methods(),
      ],
    );
  }

  List<Widget> _existingAccount(HabittSyncProvider sync) {
    final loc = AppLocalizations.of(context)!;
    return [
      NewDefaultButton.primary(
        label: loc.habittSyncContinueAs(sync.email ?? ''),
        isLoading: _busy != null,
        onPressed:
            () => _run(null, (sync) => sync.continueWithExistingAccount()),
      ),
      if (!sync.driveConnected)
        HabittSyncLink(
          label: loc.habittSyncUseOtherAccount,
          onTap: () => _run(null, (sync) => sync.auth.signOut()),
        ),
    ];
  }

  Widget _methods() {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    final apple = ProfileOption(
      cp: cp,
      text: loc.habittSyncSignInWithApple,
      isLoading: _busy?.$1 == HabittSignInMethod.apple,
      onTap:
          () => _run(
            HabittSignInMethod.apple,
            (sync) => sync.signIn((auth) => auth.signInWithApple()),
          ),
    );
    final google = ProfileOption(
      cp: cp,
      text: loc.signInWithGoogle,
      isLoading: _busy?.$1 == HabittSignInMethod.google,
      onTap:
          () => _run(
            HabittSignInMethod.google,
            (sync) => sync.signIn((auth) => auth.signInWithGoogle()),
          ),
    );
    final onApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return HabittSyncCard(
      rows: [
        if (onApple) ...[apple, google] else ...[google, apple],
        ProfileOption(
          cp: cp,
          text: loc.habittSyncSignInWithEmail,
          onTap: _busy != null ? null : () => setState(() => _emailForm = true),
        ),
      ],
    );
  }

  List<Widget> _emailFields() {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;
    return [
      NewDefaultTextField(
        controller: _email,
        hint: loc.email,
        autofocus: true,
        showBorder: true,
      ),
      const SizedBox(height: 10),
      NewDefaultTextField(
        controller: _password,
        hint: loc.habittSyncPassword,
        obscureText: true,
        showBorder: true,
        onSubmitted: (_) => _submitEmail(),
      ),
      const SizedBox(height: 16),
      if (_info != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            _info!,
            style: TextStyle(color: cp.greyText, fontSize: 14),
          ),
        ),
      NewDefaultButton.primary(
        label: _newAccount ? loc.habittSyncCreateAccount : loc.habittSyncSignIn,
        isLoading: _busy != null,
        onPressed: _submitEmail,
      ),
      const SizedBox(height: 4),
      HabittSyncLink(
        label: _newAccount ? loc.habittSyncHaveAccount : loc.habittSyncNewHere,
        onTap:
            () => setState(() {
              _newAccount = !_newAccount;
              _error = _info = null;
            }),
      ),
      if (!_newAccount)
        HabittSyncLink(
          label: loc.habittSyncForgotPassword,
          onTap: _forgotPassword,
        ),
      HabittSyncLink(
        label: loc.back,
        onTap:
            () => setState(() {
              _emailForm = false;
              _error = _info = null;
            }),
      ),
    ];
  }
}
