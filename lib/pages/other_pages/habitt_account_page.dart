import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_auth_service.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _Step { login, signUp, forgotPassword }

/// Log in, sign up, forgot password and "confirm your email" for a Habitt
/// account. Pops with true once the account can be used.
class HabittAccountPage extends StatefulWidget {
  const HabittAccountPage({super.key});

  /// Whether Habitt Sync has to go through this page first. An account that's
  /// already signed in for Drive backup doesn't: Habitt Sync offers that one.
  static bool isNeeded(HabittSyncProvider sync) => switch (sync.stage) {
    HabittSyncStage.signedOut => sync.existingAccount == null,
    HabittSyncStage.verifyEmail => true,
    _ => false,
  };

  static Future<bool> open(BuildContext context) async =>
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(builder: (_) => const HabittAccountPage()),
      ) ??
      false;

  @override
  State<HabittAccountPage> createState() => _HabittAccountPageState();
}

class _HabittAccountPageState extends State<HabittAccountPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final HabittSyncProvider _sync = context.read<HabittSyncProvider>();

  _Step _step = _Step.login;
  bool _resetSent = false;
  bool _done = false;

  /// What's running: a sign-in method, or null for anything else.
  (HabittSignInMethod?,)? _busy;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_closeWhenSignedIn);
    SharedPreferences.getInstance().then((prefs) {
      if (mounted && _name.text.isEmpty) {
        _name.text = prefs.getString('name') ?? '';
      }
    });
  }

  @override
  void dispose() {
    _sync.removeListener(_closeWhenSignedIn);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _closeWhenSignedIn() {
    if (_done || !mounted || HabittAccountPage.isNeeded(_sync)) return;
    _done = true;
    TextInput.finishAutofillContext();
    Navigator.pop(context, true);
  }

  Future<void> _run(
    HabittSignInMethod? method,
    Future<void> Function() action,
  ) async {
    if (_busy != null) return;
    final loc = AppLocalizations.of(context)!;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = (method,);
      _error = _info = null;
    });
    String? error;
    try {
      await action();
    } catch (e) {
      error = habittSyncErrorText(loc, e);
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _error = error;
    });
  }

  void _signIn(
    HabittSignInMethod method,
    Future<void> Function(HabittAuthService auth) signIn,
  ) {
    final name = _step == _Step.signUp ? _name.text.trim() : '';
    final language = Localizations.localeOf(context).languageCode;
    _run(method, () async {
      await _sync.signIn((auth) async {
        if (method == HabittSignInMethod.email) {
          await auth.setLanguage(language);
        }
        await signIn(auth);
        // before the page closes; an empty field never clears the name
        if (name.isNotEmpty) {
          await (await SharedPreferences.getInstance()).setString('name', name);
        }
      });
    });
  }

  void _submitEmail() => _signIn(
    HabittSignInMethod.email,
    (auth) =>
        _step == _Step.signUp
            ? auth.createEmailAccount(_email.text, _password.text)
            : auth.signInWithEmail(_email.text, _password.text),
  );

  void _sendReset() {
    final language = Localizations.localeOf(context).languageCode;
    _run(null, () async {
      await _sync.auth.setLanguage(language);
      await _sync.auth.sendPasswordReset(_email.text);
      if (mounted) setState(() => _resetSent = true);
    });
  }

  void _checkVerified() {
    final notYet = AppLocalizations.of(context)!.habittSyncVerifyNotYet;
    _run(null, () async {
      if (!await _sync.checkEmailVerified() && mounted) {
        setState(() => _info = notYet);
      }
    });
  }

  void _resendVerification() {
    final sent = AppLocalizations.of(context)!.habittSyncEmailSent;
    _run(null, () async {
      await _sync.auth.sendEmailVerification();
      if (mounted) setState(() => _info = sent);
    });
  }

  void _go(_Step step) {
    if (_busy != null) return;
    setState(() {
      _step = step;
      _resetSent = false;
      _error = _info = null;
    });
  }

  // --- Layout --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final verify =
        context.watch<HabittSyncProvider>().stage ==
        HabittSyncStage.verifyEmail;
    final backToLogin = !verify && _step == _Step.forgotPassword;
    final icons = cp.isDark ? Brightness.light : Brightness.dark;

    return PopScope(
      canPop: !backToLogin,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Step.login);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: icons,
          statusBarBrightness: cp.isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: icons,
          systemNavigationBarContrastEnforced: false,
        ),
        child: Scaffold(
          backgroundColor: cp.bg,
          body: GestureDetector(
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: CustomPaint(
              painter: _GlowPainter(isDark: cp.isDark),
              child: SafeArea(
                minimum: const EdgeInsets.only(bottom: 24),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 440,
                        maxHeight: 680,
                      ),
                      child: _card(cp, verify ? null : _step),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [step] null: confirm your email.
  Widget _card(ColorProvider cp, _Step? step) {
    final (top, bottom) = switch (step) {
      null => _verify(cp),
      _Step.forgotPassword => _forgotPassword(cp),
      _ => _form(cp, signUp: step == _Step.signUp),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: cp.bg,
        child: AutofillGroup(
          // [bottom] sits at the end of the card, or scrolls when it's too long
          child: LayoutBuilder(
            builder:
                (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, box.maxHeight - 48),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: top,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: bottom,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }

  (List<Widget>, List<Widget>) _form(ColorProvider cp, {required bool signUp}) {
    final loc = AppLocalizations.of(context)!;
    final onApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    final google = _provider(
      cp,
      HabittSignInMethod.google,
      label: loc.habittSyncContinueWithGoogle,
      logo: SvgPicture.asset(
        'assets/images/new-svg/google.svg',
        width: 18,
        height: 18,
      ),
      signIn: (auth) => auth.signInWithGoogle(),
    );
    final apple = _provider(
      cp,
      HabittSignInMethod.apple,
      label: loc.habittSyncContinueWithApple,
      logo: SvgPicture.asset(
        'assets/images/new-svg/apple.svg',
        width: 20,
        height: 20,
        colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
      ),
      signIn: (auth) => auth.signInWithApple(),
    );
    final label = signUp ? loc.habittSyncSignUp : loc.habittSyncLogIn;

    return (
      [
        _back(cp),
        _title(cp, label),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              signUp ? loc.habittSyncHaveAccount : loc.habittSyncNoAccount,
              style: _small(cp.greyText),
            ),
            GestureDetector(
              onTap: () => _go(signUp ? _Step.login : _Step.signUp),
              child: Container(
                color: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  signUp ? loc.habittSyncLogIn : loc.habittSyncSignUp,
                  style: _small(cp.main),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (signUp) ...[
          NewDefaultTextField(
            key: const ValueKey('name'),
            title: loc.name,
            hint: loc.name,
            controller: _name,
            autofillHints: const [AutofillHints.givenName],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
        ],
        _emailField(loc, next: true),
        const SizedBox(height: 10),
        NewDefaultTextField(
          key: const ValueKey('password'),
          title: loc.habittSyncPassword,
          hint: loc.habittSyncPassword,
          controller: _password,
          obscureText: true,
          autofillHints: [
            signUp ? AutofillHints.newPassword : AutofillHints.password,
          ],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submitEmail(),
        ),
        if (!signUp) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: NewDefaultButton.secondarySmall(
              width: null,
              label: loc.habittSyncForgotPassword,
              onPressed: () => _go(_Step.forgotPassword),
            ),
          ),
        ],
        ..._messages(cp),
      ],
      [
        NewDefaultButton.primary(
          label: label,
          isLoading: _busy?.$1 == HabittSignInMethod.email,
          onPressed: _submitEmail,
        ),
        const SizedBox(height: 24),
        Row(
          spacing: 16,
          children: [
            Expanded(child: Divider(color: cp.border, height: 0)),
            Text(
              loc.habittSyncOr,
              style: TextStyle(color: cp.lightGreyText, fontSize: 13),
            ),
            Expanded(child: Divider(color: cp.border, height: 0)),
          ],
        ),
        const SizedBox(height: 24),
        if (onApple) apple else google,
        const SizedBox(height: 15),
        if (onApple) google else apple,
      ],
    );
  }

  (List<Widget>, List<Widget>) _forgotPassword(ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    return (
      [
        _back(cp),
        _title(cp, loc.habittSyncForgotPassword),
        const SizedBox(height: 10),
        _desc(
          cp,
          _resetSent ? loc.habittSyncResetSent : loc.habittSyncForgotDesc,
        ),
        if (!_resetSent) ...[
          const SizedBox(height: 24),
          _emailField(loc, next: false),
        ],
        ..._messages(cp),
      ],
      [
        NewDefaultButton.primary(
          label: _resetSent ? loc.habittSyncLogIn : loc.habittSyncContinue,
          isLoading: _busy != null,
          onPressed: _resetSent ? () => _go(_Step.login) : _sendReset,
        ),
      ],
    );
  }

  (List<Widget>, List<Widget>) _verify(ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    return (
      [
        _back(cp),
        _title(cp, loc.habittSyncVerifyTitle),
        const SizedBox(height: 10),
        _desc(cp, loc.habittSyncVerifyDesc(_sync.email ?? '')),
        ..._messages(cp),
      ],
      [
        NewDefaultButton.primary(
          label: loc.habittSyncVerifyDone,
          isLoading: _busy != null,
          onPressed: _checkVerified,
        ),
        const SizedBox(height: 12),
        HabittSyncLink(
          label: loc.habittSyncVerifyResend,
          onTap: _resendVerification,
        ),
        HabittSyncLink(
          label: loc.habittSyncUseOtherAccount,
          onTap: () => _run(null, _sync.disconnect),
        ),
      ],
    );
  }

  // --- Pieces --------------------------------------------------------------

  TextStyle _small(Color color) =>
      TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500);

  Widget _back(ColorProvider cp) => Align(
    alignment: Alignment.centerLeft,
    child: Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: GestureDetector(
        onTap: () => Navigator.maybePop(context),
        child: Container(
          color: Colors.transparent,
          width: 48,
          height: 36,
          alignment: Alignment.centerLeft,
          margin: const EdgeInsets.only(bottom: 10),
          child: SvgPicture.asset(
            'assets/images/new-svg/back.svg',
            colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
          ),
        ),
      ),
    ),
  );

  Widget _title(ColorProvider cp, String text) => Text(
    text,
    style: TextStyle(
      color: cp.text,
      fontSize: 32,
      fontWeight: FontWeight.w500,
      height: 1.2,
    ),
  );

  Widget _desc(ColorProvider cp, String text) =>
      Text(text, style: TextStyle(color: cp.greyText, fontSize: 16));

  Widget _emailField(AppLocalizations loc, {required bool next}) =>
      NewDefaultTextField(
        key: const ValueKey('email'),
        title: loc.email,
        hint: loc.email,
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        textInputAction: next ? TextInputAction.next : TextInputAction.done,
        onSubmitted: next ? null : (_) => _sendReset(),
      );

  List<Widget> _messages(ColorProvider cp) => [
    if (_error != null || _info != null) const SizedBox(height: 16),
    HabittSyncError(_error),
    if (_info != null)
      Text(_info!, style: TextStyle(color: cp.greyText, fontSize: 14)),
  ];

  Widget _provider(
    ColorProvider cp,
    HabittSignInMethod method, {
    required String label,
    required Widget logo,
    required Future<void> Function(HabittAuthService auth) signIn,
  }) => NewDefaultButton(
    height: 48,
    isGradient: false,
    color: cp.bg,
    borderColor: cp.border,
    textColor: cp.text,
    textStyle: TextStyle(
      color: cp.text,
      fontSize: 16,
      fontWeight: FontWeight.w500,
    ),
    prefix: logo,
    label: label,
    isLoading: _busy?.$1 == method,
    onPressed: () => _signIn(method, signIn),
  );
}

/// The blurred blue and green glow behind the card, in the proportions of the
/// 375 × 812 design. Painted because flutter_svg can't blur.
class _GlowPainter extends CustomPainter {
  const _GlowPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 375, size.height / 812);

    void glow(Offset center, double rx, double ry, double degrees, Color c) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(degrees * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
          Paint()
            ..color = c
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 112.9),
        )
        ..restore();
    }

    glow(
      const Offset(-54.5, 303.6),
      178.5,
      223,
      30.32,
      isDark ? const Color(0xFF83BCFF) : const Color(0xFF94BCEB),
    );
    glow(
      const Offset(288.3, 395.6),
      196.3,
      324.9,
      34.56,
      const Color(0xFF7CE4BB),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.isDark != isDark;
}
