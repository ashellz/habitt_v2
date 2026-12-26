import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/config/feature_flags.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/pages/other_pages/habitt_account_page.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/billing_service.dart';
import 'package:habitt/services/color_service.dart';
import 'package:habitt/services/plus_store.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/plus_thanks_flow.dart';
import 'package:habitt/util/plus_welcome.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/paywall/breathing_opacity.dart';
import 'package:habitt/widgets/paywall/plan_carousel.dart';
import 'package:habitt/widgets/paywall/plus_header.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Sells Habitt Plus. Closes itself once Plus is active. See
/// docs/habitt_plus.md.
class PaywallPage extends StatefulWidget {
  const PaywallPage({
    super.key,
    this.reason = PaywallReason.general,
    this.store = const PlusStore(),
    this.plans,
    this.onDone,
  });

  final PaywallReason reason;
  final PlusStore store;

  /// Plans that are loaded already, so nothing has to appear.
  final List<PlusPlan>? plans;

  /// Replaces closing the page, for onboarding. Called when it was skipped too.
  final VoidCallback? onDone;

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

enum _Busy { purchase, restore, logIn }

class _PaywallPageState extends State<PaywallPage> {
  late final PlusStore _store = widget.store;
  List<PlusPlan> _plans = const [];
  PlusPlan? _selected;
  bool _loading = false;
  _Busy? _busy;
  String? _message;
  Timer? _messageTimer;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _store.plus.addListener(_closeWhenUnlocked);
    final plans = widget.plans;
    if (plans != null && plans.isNotEmpty) {
      _setPlans(plans);
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _store.plus.removeListener(_closeWhenUnlocked);
    _messageTimer?.cancel();
    super.dispose();
  }

  void _setPlans(List<PlusPlan> plans) {
    _plans = plans;
    // sorted, so this is the yearly one when there is one
    _selected = plans.firstOrNull;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final plans = await _store.plans();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _setPlans(plans);
    });
  }

  // ─── Closing ──────────────────────────────────────────────

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    final onDone = widget.onDone;
    onDone != null ? onDone() : Navigator.of(context).pop();
  }

  bool _welcomed = false;

  Future<void> _closeWhenUnlocked() async {
    if (_closed || _welcomed || !mounted || !_store.plus.value) return;
    _welcomed = true;
    skipPlusThanks().ignore();
    // over the paywall, so what comes after it waits for the thank-you
    await showPlusWelcome(context);
    _close();
  }

  // ─── Actions ──────────────────────────────────────────────

  /// Runs [action], which returns what to tell the user, if anything.
  Future<void> _run(_Busy busy, Future<String?> Function() action) async {
    if (_busy != null) return;
    HapticFeedback.selectionClick();
    _messageTimer?.cancel();
    setState(() {
      _busy = busy;
      // restoring keeps the last answer up: clearing it would flash the plan's
      // terms for a moment before the same answer comes back
      if (busy == _Busy.purchase) _message = null;
    });
    String? message;
    try {
      message = await action();
    } catch (e) {
      debugPrint('[PAYWALL] ${busy.name} failed: ${e.runtimeType}');
      if (mounted) message = AppLocalizations.of(context)!.plusFailed;
    }
    if (!mounted) return;
    setState(() {
      _busy = null;
      _message = message;
    });
    // answers give the plan's terms their place back, a pending purchase stays
    if (message != null && message != AppLocalizations.of(context)!.plusPending) {
      _messageTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _message = null);
      });
    }
  }

  Future<void> _purchase(AppLocalizations loc, PlusPlan plan) =>
      _run(_Busy.purchase, () async {
        return switch (await _store.purchase(plan)) {
          PurchaseOutcome.failed => loc.plusFailed,
          PurchaseOutcome.pending => loc.plusPending,
          _ => null,
        };
      });

  Future<void> _restore(AppLocalizations loc) => _run(
    _Busy.restore,
    () async => await _store.restore() ? null : loc.plusNotFound,
  );

  /// For people who subscribed on a phone from the other store: Plus belongs
  /// to their Habitt account.
  Future<void> _logIn(AppLocalizations loc) => _run(_Busy.logIn, () async {
    final sync = context.read<HabittSyncProvider>();
    if (HabittAccountPage.isNeeded(sync) &&
        !await HabittAccountPage.open(context)) {
      return null;
    }
    final uid = sync.auth.currentUser?.uid;
    if (uid == null) return null;
    await _store.identify(uid);
    return _store.plus.value ? null : loc.plusNotFoundAccount;
  });

  void _openUrl(String page) =>
      launchUrl(
        Uri.parse('https://ashellz.github.io/habitt_v2/$page.html'),
        mode: LaunchMode.externalApplication,
      ).ignore();

  // ─── Layout ───────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return PopScope(
      canPop: widget.onDone == null,
      child: AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xFF0184C0),
          body: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/paywall_background.png',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _topBar(loc),
                    Expanded(child: _scrolling(loc)),
                    _bottom(loc),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations loc) {
    final skip = widget.onDone != null;
    return Align(
      alignment:
          skip ? AlignmentDirectional.centerEnd : AlignmentDirectional.topStart,
      child: Semantics(
        button: true,
        label:
            skip ? null : MaterialLocalizations.of(context).backButtonTooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _busy == null ? _close : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child:
                skip
                    ? Text(loc.notNow, style: _textStyle(16))
                    : SvgPicture.asset(
                      'assets/images/new-svg/back.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        Colors.white,
                        BlendMode.srcIn,
                      ),
                    ),
          ),
        ),
      ),
    );
  }

  Widget _scrolling(AppLocalizations loc) {
    const side = EdgeInsets.symmetric(horizontal: 16);
    final selected = _selected;

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      children: [
        Padding(padding: side, child: PlusHeader(reason: widget.reason)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Divider(
            height: 1,
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
        if (selected != null)
          PlanCarousel(
            plans: _plans,
            selected: selected,
            onSelected:
                (plan) => setState(() {
                  _messageTimer?.cancel();
                  _selected = plan;
                  _message = null;
                }),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
            child:
                _loading
                    ? const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                    : Text(
                      loc.paywallProductsUnavailable,
                      textAlign: TextAlign.center,
                      style: _textStyle(16),
                    ),
          ),
      ],
    );
  }

  Widget _bottom(AppLocalizations loc) {
    final plan = _selected;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_message ?? (plan == null ? null : _terms(loc, plan))
              case final text?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: _message != null,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: _textStyle(14),
                ),
              ),
            ),
          NewDefaultButton(
            width: double.infinity,
            color: Colors.white,
            textColor: BrandColors.green,
            isLoading: _loading || _busy == _Busy.purchase,
            label: plan == null ? loc.habittSyncTryAgain : _action(loc, plan),
            onPressed:
                () => plan == null ? _load() : _purchase(loc, plan).ignore(),
          ),
          // ─── Links ──────────────────────────────────────
          if (_offersLogIn)
            Center(
              child: _link(
                loc.plusLogIn,
                () => _logIn(loc),
                busy: _busy == _Busy.logIn,
              ),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            children: [
              _link(
                loc.paywallRestorePurchases,
                () => _restore(loc),
                busy: _busy == _Busy.restore,
              ),
              _link(loc.termsOfService, () => _openUrl('tos')),
              _link(loc.privacyPolicy, () => _openUrl('privacy')),
            ],
          ),
        ],
      ),
    );
  }

  /// Onboarding stays free of accounts.
  bool get _offersLogIn =>
      kHabittSyncEnabled && widget.reason != PaywallReason.onboarding;

  String _action(AppLocalizations loc, PlusPlan plan) =>
      plan.period == PlusPeriod.lifetime
          ? loc.plusBuy
          : plan.trialDays > 0
          ? loc.plusTry
          : loc.plusSubscribe;

  String _terms(AppLocalizations loc, PlusPlan plan) {
    final price = plan.priceString;
    final trial = plan.trialDays > 0 ? loc.plusTrialDays(plan.trialDays) : null;
    return switch (plan.period) {
      PlusPeriod.lifetime => loc.plusTermsLifetime,
      PlusPeriod.yearly =>
        trial == null
            ? loc.plusTermsYearly(price)
            : loc.plusTermsTrialYearly(trial, price),
      PlusPeriod.monthly =>
        trial == null
            ? loc.plusTermsMonthly(price)
            : loc.plusTermsTrialMonthly(trial, price),
    };
  }

  Widget _link(String text, VoidCallback onTap, {bool busy = false}) =>
      Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _busy == null ? onTap : null,
          child: BreathingOpacity(
            active: busy,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Text(text, style: _textStyle(13)),
            ),
          ),
        ),
      );

  static TextStyle _textStyle(double size) => TextStyle(
    color: Colors.white,
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );
}
