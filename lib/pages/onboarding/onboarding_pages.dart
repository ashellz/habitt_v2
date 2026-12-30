import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/plus_plan.dart';
import 'package:habitt/models/premade_habit_template.dart';
import 'package:habitt/pages/home_page.dart';
import 'package:habitt/pages/onboarding/choose_app_language.dart';
import 'package:habitt/pages/other_pages/paywall_page.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/providers/notifications_provider.dart';
import 'package:habitt/providers/preferences_provider.dart';
import 'package:habitt/util/onboarding_draft.dart';
import 'package:habitt/util/onboarding_services.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/util/whats_new.dart';
import 'package:habitt/widgets/onboarding/answer_step.dart';
import 'package:habitt/widgets/onboarding/first_step.dart';
import 'package:habitt/widgets/onboarding/name_step.dart';
import 'package:habitt/widgets/onboarding/onboarding_slide_page.dart';
import 'package:habitt/widgets/onboarding/pick_step.dart';
import 'package:habitt/widgets/onboarding/question_step.dart';
import 'package:habitt/widgets/onboarding/remind_step.dart';
import 'package:habitt/widgets/onboarding/setup_step.dart';
import 'package:habitt/widgets/onboarding/welcome_step.dart';
import 'package:habitt/widgets/sheets/habit_sheet.dart' show getUniqueId;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _Step {
  language,
  welcome,
  pick,
  setup,
  remind,
  denied,
  question,
  // one per StreakBreaker, in its order
  answerForgetting,
  answerNoPlan,
  answerLowEnergy,
  answerMissedDay,
  first,
  done,
  name,
  paywall,
}

/// First launch: language, the promise, picking and setting up habits,
/// reminders, logging the first one, the user's name, and Habitt Plus once at the
/// very end. No support or review asks here.
class OnboardingPages extends StatefulWidget {
  const OnboardingPages({
    super.key,
    this.services = const OnboardingServices(),
    this.onFinished,
  });

  final OnboardingServices services;

  /// Replaces the move to [HomePage], for tests.
  final VoidCallback? onFinished;

  @override
  State<OnboardingPages> createState() => _OnboardingPagesState();
}

class _OnboardingPagesState extends State<OnboardingPages> {
  final List<_Step> _history = [_Step.language];
  final List<OnboardingDraft> _drafts = [];
  int _customCount = 0;

  bool _remindersOn = false;
  bool _askedAlarmPermissions = false;
  final Set<StreakBreaker> _breakers = {};
  bool _chosePlan = false;

  // the habits as created for the first completion step
  List<Habit> _created = [];
  Habit? _completed;
  Timer? _celebrate;
  HabitProvider? _habits;
  bool _busy = false;

  // loaded from the start, so the paywall never opens with a spinner
  late final Future<List<PlusPlan>> _loadingPlans = widget.services.plusPlans();
  List<PlusPlan> _plans = const [];

  // the steps have a navigator of their own, for real page transitions
  final _navigator = GlobalKey<NavigatorState>();
  final _heroes = MaterialApp.createMaterialHeroController();

  _Step get _step => _history.last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_habits == null) {
      _habits = context.read<HabitProvider>()..addListener(_checkCompletion);
      widget.services.loadHealth(context);
      _loadingPlans.ignore();
    }
  }

  @override
  void dispose() {
    _celebrate?.cancel();
    _habits?.removeListener(_checkCompletion);
    _heroes.dispose();
    super.dispose();
  }

  void _go(_Step step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _history.add(step));
  }

  Future<void> _back() async {
    if (_history.length == 1 || _busy) return;
    if (_step == _Step.first) await _discard();
    if (!mounted) return;
    setState(() => _history.removeLast());
  }

  void _toggleBreaker(StreakBreaker value) {
    setState(() {
      if (!_breakers.remove(value)) _breakers.add(value);
    });
  }

  List<StreakBreaker> get _picked =>
      StreakBreaker.values.where(_breakers.contains).toList();

  /// The answer to the next picked reason after [current], then the habits.
  void _nextAnswer([StreakBreaker? current]) {
    // the plan answer was taken back together with its reason
    if (current == null &&
        _chosePlan &&
        !_breakers.contains(StreakBreaker.noPlan)) {
      _chosePlan = false;
      context.read<PreferencesProvider>().setShowPlanView(false);
    }
    final next =
        _picked
            .where((b) => current == null || b.index > current.index)
            .firstOrNull;
    if (next == null) {
      _createHabits();
    } else {
      _go(_Step.values[_Step.answerForgetting.index + next.index]);
    }
  }

  void _toggle(PremadeHabitTemplate template) {
    setState(() {
      final index = _drafts.indexWhere(
        (d) => d.template?.type == template.type,
      );
      if (index == -1) {
        _drafts.add(OnboardingDraft.fromTemplate(template));
      } else {
        _drafts.removeAt(index);
      }
    });
  }

  void _addOwn(String name, String icon) {
    setState(() {
      _drafts.add(
        OnboardingDraft.custom(number: ++_customCount, name: name, icon: icon),
      );
    });
  }

  void _remove(OnboardingDraft draft) {
    setState(() {
      _drafts.remove(draft);
      // nothing left to set up
      if (_drafts.isEmpty) _history.removeLast();
    });
  }

  Future<void> _setHealth(OnboardingDraft draft, bool value) async {
    if (!value) {
      draft.health = false;
      return;
    }
    draft.health = await widget.services.connectHealth(context);
  }

  void _setReminders(bool on) {
    _remindersOn = on;
    for (final draft in _drafts) {
      draft.remind = on;
      if (!on) draft.alarm = false;
    }
  }

  Future<void> _remind() async {
    if (_busy) return;
    _busy = true;
    final allowed = await widget.services.enableReminders(context);
    _busy = false;
    if (!mounted) return;
    _setReminders(allowed);
    _go(allowed ? _Step.question : _Step.denied);
  }

  // the user may have allowed them in Settings meanwhile
  Future<void> _leaveDenied() async {
    if (await widget.services.notificationsAllowed() && mounted) {
      _setReminders(await widget.services.enableReminders(context));
    }
    if (mounted) _go(_Step.question);
  }

  Future<void> _setAlarm(OnboardingDraft draft, bool value) async {
    draft.alarm = value;
    if (value && !_askedAlarmPermissions) {
      _askedAlarmPermissions = true;
      await widget.services.requestAlarmPermissions();
    }
  }

  Future<void> _allowAlarms() async {
    final allowed = await widget.services.enableReminders(context);
    if (!mounted) return;
    if (allowed) setState(() => _setReminders(true));
  }

  /// Creates the habits and moves to the first completion.
  Future<void> _createHabits() async {
    if (_busy) return;
    _busy = true;
    final habits = context.read<HabitProvider>();
    final loc = AppLocalizations.of(context)!;
    final ids = <int>{};

    final created = [
      for (final draft in _drafts)
        () {
          var id = getUniqueId();
          while (!ids.add(id)) {
            id = getUniqueId();
          }
          return draft.toHabit(loc, id: id);
        }(),
    ];
    for (final habit in created) {
      habits.addHabit(habit);
    }
    _created = created;
    // the habits exist from here on, a relaunch must not create them again
    await _setDidOnboard(true);
    _busy = false;
    if (mounted) _go(_Step.first);
  }

  Future<void> _discard() async {
    _busy = true;
    final created = _created;
    _created = [];
    await _habits!.discardOnboardingHabits(created);
    await _setDidOnboard(false);
    _busy = false;
  }

  Future<void> _setDidOnboard(bool value) async {
    if (value) {
      // nothing is new to a new user
      context.read<PreferencesProvider>().setLastSeenVersion(kWhatsNewVersion);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('didOnboard', value);
  }

  void _checkCompletion() {
    if (!mounted || _step != _Step.first || _celebrate != null) return;
    if (!_created.any((h) => h.completed)) return;
    HapticFeedback.mediumImpact();
    // the card gets to finish its own animation first
    _celebrate = Timer(const Duration(milliseconds: 700), () {
      _celebrate = null;
      if (!mounted || _step != _Step.first) return;
      final done = _created.where((h) => h.completed).firstOrNull;
      if (done == null) return;
      _completed = done;
      _go(_Step.done);
    });
  }

  Future<void> _finish() async {
    if (_busy) return;
    _busy = true;
    await _setDidOnboard(true);
    if (!mounted) return;
    widget.services.syncHealth(context, _created);
    _busy = false;
    _go(_Step.name);
  }

  Future<void> _leaveName(String? name) async {
    if (_busy) return;
    _busy = true;
    FocusManager.instance.primaryFocus?.unfocus();
    if (name != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('name', name);
    }

    // Everything is saved from here on. Without plans to show (offline, already
    // subscribed, no store) the app just opens.
    final plans = await _loadingPlans.timeout(
      const Duration(seconds: 2),
      onTimeout: () => const [],
    );
    if (!mounted) return;
    if (plans.isEmpty) return _leave();
    _plans = plans;
    _busy = false;
    _go(_Step.paywall);
  }

  bool _left = false;

  void _leave() {
    if (_left) return;
    _left = true;
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
      return;
    }
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
  }

  Widget _answer(StreakBreaker breaker) {
    // the bar keeps moving through the answers, "first" fills it
    final progress =
        0.8 + 0.2 * (_picked.indexOf(breaker) + 1) / (_picked.length + 1);
    void next() => _nextAnswer(breaker);

    switch (breaker) {
      case StreakBreaker.forgetting:
        return AlarmAnswerStep(
          progress: progress,
          drafts: _drafts,
          notificationsOn: _remindersOn,
          onAlarmChanged: _setAlarm,
          onAllow: _allowAlarms,
          onBack: _back,
          onNext: next,
        );
      case StreakBreaker.noPlan:
        void choose(bool plan) {
          _chosePlan = plan;
          context.read<PreferencesProvider>().setShowPlanView(plan);
          next();
        }
        return PlanAnswerStep(
          progress: progress,
          drafts: _drafts,
          onUsePlan: () => choose(true),
          onKeepList: () => choose(false),
          onBack: _back,
        );
      case StreakBreaker.lowEnergy:
        return LighterAnswerStep(
          progress: progress,
          onBack: _back,
          onNext: next,
        );
      case StreakBreaker.missedDay:
        final notifications = context.watch<NotificationsProvider>();
        return MissedAnswerStep(
          progress: progress,
          notificationsOn: _remindersOn,
          checkInEnabled: notifications.goalCheckInSetting,
          onCheckInChanged: notifications.setGoalCheckInEnabled,
          onBack: _back,
          onNext: next,
        );
    }
  }

  Widget _content(_Step step) {
    switch (step) {
      case _Step.language:
        return ChooseAppLanguage(onNext: () => _go(_Step.welcome));
      case _Step.welcome:
        return WelcomeStep(onStart: () => _go(_Step.pick));
      case _Step.pick:
        return PickStep(
          drafts: _drafts,
          onToggle: _toggle,
          onAddOwn: _addOwn,
          onBack: _back,
          onNext: () => _go(_Step.setup),
          onExplore: () {
            _drafts.clear();
            _finish();
          },
        );
      case _Step.setup:
        return SetupStep(
          drafts: _drafts,
          canSync: (draft) => widget.services.canSync(context, draft),
          onHealthChanged: _setHealth,
          onRemove: _remove,
          onBack: _back,
          onNext: () => _go(_Step.remind),
        );
      case _Step.remind:
        return RemindStep(
          drafts: _drafts,
          onBack: _back,
          onRemind: _remind,
          onSkip: () {
            _setReminders(false);
            _go(_Step.question);
          },
        );
      case _Step.denied:
        return RemindDeniedStep(
          onBack: _back,
          onNext: _leaveDenied,
          onOpenSettings: widget.services.openSystemSettings,
        );
      case _Step.question:
        return QuestionStep(
          selected: _breakers,
          onToggle: _toggleBreaker,
          onBack: _back,
          onNext: _nextAnswer,
          onNone: () {
            _breakers.clear();
            _nextAnswer();
          },
        );
      case _Step.answerForgetting:
        return _answer(StreakBreaker.forgetting);
      case _Step.answerNoPlan:
        return _answer(StreakBreaker.noPlan);
      case _Step.answerLowEnergy:
        return _answer(StreakBreaker.lowEnergy);
      case _Step.answerMissedDay:
        return _answer(StreakBreaker.missedDay);
      case _Step.first:
        return FirstStep(habits: _created, onBack: _back, onNotYet: _finish);
      case _Step.done:
        return DoneStep(habit: _completed!, onStart: _finish);
      case _Step.name:
        return NameStep(onDone: _leaveName);
      case _Step.paywall:
        return PaywallPage(
          reason: PaywallReason.onboarding,
          plans: _plans,
          store: widget.services.plusStore,
          onDone: _leave,
        );
    }
  }

  Page<void> _page(_Step step) {
    final key = ValueKey(step);
    final child = _content(step);
    return switch (step) {
      _Step.language || _Step.welcome => MaterialPage(key: key, child: child),
      // no swiping back from the celebration and what follows it
      _Step.done ||
      _Step.name ||
      _Step.paywall => MaterialPage(key: key, canPop: false, child: child),
      _ => OnboardingSlidePage(key: key, child: child),
    };
  }

  void _systemBack() {
    // a sheet or page a step opened closes first
    Route<dynamic>? top;
    _navigator.currentState?.popUntil((route) {
      top = route;
      return true;
    });
    if (top != null && top!.settings is! Page) {
      _navigator.currentState!.maybePop();
    } else if (_step == _Step.done) {
      _finish();
    } else if (_step == _Step.name) {
      _leaveName(null);
    } else if (_step == _Step.paywall) {
      _leave();
    } else {
      _back();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // after the celebration there's nothing to go back to
      canPop: _history.length == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _systemBack();
      },
      child: HeroControllerScope(
        controller: _heroes,
        child: Navigator(
          key: _navigator,
          pages: [for (final step in _history) _page(step)],
          // the swipe back on iOS removes a page by itself
          onDidRemovePage: (page) {
            if (_history.length > 1 && page.key == ValueKey(_step)) {
              setState(() => _history.removeLast());
            }
          },
        ),
      ),
    );
  }
}
