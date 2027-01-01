import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/insights_provider.dart';
import 'package:habitt/services/insights/insight_recap.dart';
import 'package:habitt/util/paywall_navigator.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/habitt_sync/bloom_route.dart';
import 'package:habitt/widgets/insights/insight_parts.dart';
import 'package:habitt/widgets/insights/insight_text.dart';
import 'package:habitt/widgets/insights/recap_card.dart';
import 'package:habitt/widgets/insights/year_recap/scene_completed.dart';
import 'package:habitt/widgets/insights/year_recap/scene_days.dart';
import 'package:habitt/widgets/insights/year_recap/scene_habit.dart';
import 'package:habitt/widgets/insights/year_recap/scene_most.dart';
import 'package:habitt/widgets/insights/year_recap/scene_perfect.dart';
import 'package:habitt/widgets/insights/year_recap/scene_streak.dart';
import 'package:habitt/widgets/insights/year_recap/scene_waiting.dart';
import 'package:habitt/widgets/insights/year_recap/scene_year.dart';
import 'package:habitt/widgets/insights/year_recap/story_clock.dart';
import 'package:habitt/widgets/insights/year_recap/story_glow.dart';
import 'package:habitt/widgets/insights/year_recap/story_parts.dart';
import 'package:habitt/widgets/insights/year_recap/story_sounds.dart';
import 'package:provider/provider.dart';

/// The scenes of the story, and how long each plays.
enum StoryPart {
  opening(5.2),
  completed(4.8),
  days(5.4),
  most(4.8),
  streak(4.6),
  perfect(4.8),
  habit(6.4),

  /// Without Plus: a question in place of [habit], then what else there is.
  locked(3.4, sells: true),
  waiting(2, sells: true),
  closing(3);

  const StoryPart(this.seconds, {this.sells = false});

  final double seconds;

  /// Offers Plus, and waits for an answer instead of moving on.
  final bool sells;

  /// What happened is free, what it says about the user is part of Plus. With
  /// [reveal] only what was missing without it, the answer first.
  static List<StoryPart> of(
    Recap recap,
    InsightsProvider insights, {
    bool reveal = false,
  }) {
    final plus = insights.hasPlus;
    final best = recap.habitOfPeriod != null;
    final ranked = recap.top.length > 1;
    if (reveal) return [if (best) habit, if (ranked) most, closing];
    return [
      opening,
      completed,
      days,
      if (plus && ranked) most,
      if (StreakScene.shows(recap)) streak,
      if (PerfectScene.shows(recap)) perfect,
      if (plus && best) habit,
      if (!plus) ...[
        if (best) locked,
        if (WaitingResult.of(recap, insights).isNotEmpty) waiting,
      ],
      closing,
    ];
  }
}

/// The yearly recap as a short film: it plays by itself, a tap or Next goes on,
/// a tap on the left goes back and holding pauses. Open it with a [BloomRoute].
class YearStoryPage extends StatefulWidget {
  const YearStoryPage({
    super.key,
    required this.recap,
    required this.onDone,
    this.reveal = false,
    this.soundOn = false,
    this.afterwards,
    this.unlock = openPaywall,
  });

  final Recap recap;

  /// Right after getting Plus, or later the first time it is opened with it.
  final bool reveal;
  final bool soundOn;

  /// Runs after [onDone]: what the paywall left for later.
  final VoidCallback? afterwards;

  /// The paywall, replaced in tests.
  final Future<bool> Function(
    BuildContext context, [
    PaywallReason reason,
    void Function(VoidCallback offer)? onOffer,
  ])
  unlock;

  /// The end, or the close button.
  final void Function(BuildContext context) onDone;

  @override
  State<YearStoryPage> createState() => _YearStoryPageState();
}

class _YearStoryPageState extends State<YearStoryPage>
    with TickerProviderStateMixin {
  late final List<StoryPart> _parts;

  /// One for each scene, so that the one that leaves stands still.
  late final List<AnimationController> _plays;
  late final AnimationController _shift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  late final AppLifecycleListener _lifecycle;

  int _index = 0;
  int _last = 0;
  List<StoryCue> _cues = const [];
  int _nextCue = 0;
  bool _started = false;
  bool _still = false;
  bool _done = false;
  bool _asking = false;

  /// Made on the first tap on the speaker.
  StorySounds? _sounds;
  late bool _soundOn = widget.soundOn;

  /// The reveal waits for the glow, its first scene has no wait of its own.
  Timer? _lead;

  AnimationController get _play => _plays[_index];
  bool get _isLast => _index == _parts.length - 1;

  @override
  void initState() {
    super.initState();
    final insights = context.read<InsightsProvider>();
    _parts = StoryPart.of(widget.recap, insights, reveal: widget.reveal);
    if (_soundOn) {
      _sounds =
          StorySounds.create()
            ..prepare()
            ..music(true);
    }
    _plays = [
      for (final (i, part) in _parts.indexed)
        AnimationController(
            vsync: this,
            duration: Duration(milliseconds: (part.seconds * 1000).round()),
          )
          ..addListener(() => _vibrate(i))
          ..addStatusListener((status) {
            if (status.isCompleted) _ended(i);
          }),
    ];
    _lifecycle = AppLifecycleListener(onHide: _pause, onShow: _resume);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      insights
        ..markStorySeen(widget.recap.period.year)
        ..markRecapSeen(widget.recap.period);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    if (widget.reveal && !_still) {
      HapticFeedback.mediumImpact();
      if (_soundOn) _sounds?.play(StorySound.whoosh);
      _lead = Timer(const Duration(milliseconds: 1000), _start);
    } else {
      _start();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _lead?.cancel();
    _sounds?.dispose();
    for (final c in _plays) {
      c.dispose();
    }
    _shift.dispose();
    super.dispose();
  }

  // ─── Playing ──────────────────────────────────────────────

  void _start() {
    _lead?.cancel();
    _lead = null;
    _nextCue = 0;
    _cues = switch (_parts[_index]) {
      StoryPart.opening => YearScene.cues(
        context.read<InsightsProvider>().habitEmojis.length,
      ),
      StoryPart.completed => CompletedScene.cues,
      StoryPart.days => DaysScene.cues,
      StoryPart.most => MostScene.cues,
      StoryPart.streak => StreakScene.cues,
      StoryPart.perfect => PerfectScene.cues(widget.recap.perfectRun!),
      StoryPart.habit => HabitScene.cues,
      StoryPart.locked => HabitScene.lockedCues,
      StoryPart.waiting => WaitingScene.cues(_waiting.length),
      StoryPart.closing => YearScene.closingCues,
    };
    if (_still) {
      _play.value = 1;
    } else {
      _play.forward(from: 0);
    }
  }

  void _vibrate(int i) {
    if (i != _index || _still) return;
    final now = _play.value * _parts[i].seconds;
    StoryCue? due;
    while (_nextCue < _cues.length && _cues[_nextCue].at <= now) {
      due = _cues[_nextCue++];
    }
    // after a slow frame only the last one, not all at once
    due?.play();
    if (due?.sound case final sound? when _soundOn) _sounds?.play(sound);
  }

  void _ended(int i) {
    // with a screen reader or reduced motion nothing moves on by itself
    if (i != _index || _isLast || _still || _parts[i].sells) return;
    if (MediaQuery.accessibleNavigationOf(context)) return;
    _go(1);
  }

  void _pause() {
    _sounds?.music(false);
    _lead?.cancel();
    _play.stop();
  }

  void _resume() {
    if (_soundOn && !_done && !_asking) _sounds?.music(true);
    if (_still || _done || _asking || _play.isCompleted) return;
    // it may have been stopped before the first scene began
    _lead == null ? _play.forward() : _start();
  }

  void _go(int by) {
    if (_done) return;
    if (by > 0 && _isLast) return _finish();
    final to = (_index + by).clamp(0, _parts.length - 1);
    _play.stop();
    setState(() {
      _last = _index;
      _index = to;
    });
    if (_still) {
      _shift.value = 1;
    } else if (_last != _index) {
      _shift.forward(from: 0);
    }
    _start();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _pause();
    widget.onDone(context);
    widget.afterwards?.call();
  }

  // ─── Plus ─────────────────────────────────────────────────

  List<WaitingResult> get _waiting =>
      WaitingResult.of(widget.recap, context.read<InsightsProvider>());

  /// Goes on with the answer after buying. Closing the paywall leaves the
  /// story where it was.
  Future<void> _unlock() async {
    if (_asking || _done) return;
    _asking = true;
    _pause();
    VoidCallback? afterwards;
    final unlocked = await widget.unlock(
      context,
      PaywallReason.insights,
      (offer) => afterwards = offer,
    );
    _asking = false;
    if (!mounted) return;
    if (!unlocked) return _resume();
    _done = true;
    if (!widget.recap.hasReveal) {
      widget.onDone(context);
      afterwards?.call();
      return;
    }
    Navigator.of(context).pushReplacement(
      BloomRoute<void>(
        builder:
            (_) => YearStoryPage(
              recap: widget.recap,
              onDone: widget.onDone,
              reveal: true,
              soundOn: _soundOn,
              afterwards: afterwards,
            ),
      ),
    );
  }

  void _toggleSound() {
    HapticFeedback.selectionClick();
    setState(() => _soundOn = !_soundOn);
    if (!_soundOn) {
      _sounds?.music(false);
      return;
    }
    final sounds = _sounds ??= StorySounds.create()..prepare();
    // so that the tap is heard too
    sounds
      ..play(StorySound.pop)
      ..music(true);
  }

  void _tap(TapUpDetails details) {
    final back =
        details.globalPosition.dx < MediaQuery.sizeOf(context).width / 3;
    HapticFeedback.selectionClick();
    _go(back ? -1 : 1);
  }

  // ─── Layout ───────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final insights = context.watch<InsightsProvider>();
    final text = InsightText(context, insights);
    final best = widget.recap.habitOfPeriod;
    final intro = BloomRoute.introOf(context);
    final icons = cp.isDark ? Brightness.light : Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: cp.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        // painted with the glow, so it can bloom over the screen below
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: EmojiColorsBuilder(
                emojis: [if (best != null) text.emoji(best.habitId)],
                builder: (context, colors) {
                  StoryGlow glow(int i) => switch (_parts[i]) {
                    StoryPart.completed => StoryGlow.completed(cp.isDark),
                    StoryPart.days => StoryGlow.days(cp.isDark),
                    StoryPart.most => StoryGlow.most(cp.isDark),
                    StoryPart.streak => StoryGlow.streak(cp.isDark),
                    StoryPart.habit => StoryGlow.habit(
                      cp.isDark,
                      colors.firstOrNull,
                    ),
                    StoryPart.perfect => StoryGlow.perfect(cp.isDark),
                    StoryPart.locked => StoryGlow.locked(cp.isDark),
                    StoryPart.waiting => StoryGlow.waiting(cp.isDark),
                    StoryPart.opening ||
                    StoryPart.closing => StoryGlow.home(cp.isDark),
                  };
                  return CustomPaint(
                    painter: StoryGlowPainter(
                      background: cp.bg,
                      intro: intro,
                      shift: _shift,
                      from: glow(_last),
                      to: glow(_index),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              minimum: const EdgeInsets.only(top: 12, bottom: 16),
              child: Column(
                children: [
                  _FadeIn(intro: intro, child: _top(cp, text)),
                  Expanded(child: _stage()),
                  _FadeIn(intro: intro, child: _button(cp)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _top(ColorProvider cp, InsightText text) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ExcludeSemantics(
            child: Row(
              spacing: 4,
              children: [
                for (var i = 0; i < _parts.length; i++)
                  Expanded(
                    child: _ProgressBar(
                      value:
                          // nothing runs out where it waits for an answer
                          i == _index && !_parts[i].sells
                              ? _play
                              : AlwaysStoppedAnimation(i <= _index ? 1 : 0),
                      color: cp.text,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  capitalized(
                    loc.insightsRecapTitle(text.period(widget.recap.period)),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // there is none with reduced motion
              if (!_still)
                _iconButton(
                  cp,
                  icon: _soundOn ? 'sound-on' : 'sound-off',
                  label: loc.recapStorySound,
                  size: 22,
                  toggled: _soundOn,
                  onTap: _toggleSound,
                ),
              _iconButton(
                cp,
                icon: 'close',
                label: MaterialLocalizations.of(context).closeButtonTooltip,
                size: 20,
                onTap: _finish,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _iconButton(
    ColorProvider cp, {
    required String icon,
    required String label,
    required double size,
    required VoidCallback onTap,
    bool? toggled,
  }) => Semantics(
    button: true,
    label: label,
    toggled: toggled,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: SvgPicture.asset(
            insightIcon(icon),
            width: size,
            height: size,
            colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
          ),
        ),
      ),
    ),
  );

  Widget _stage() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTapUp: _tap,
    onLongPressStart: (_) => _pause(),
    onLongPressEnd: (_) => _resume(),
    onLongPressCancel: _resume,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: AnimatedSwitcher(
        duration: _still ? Duration.zero : const Duration(milliseconds: 300),
        child: SizedBox.expand(
          key: ValueKey(_index),
          child: FittedBox(
            child: SizedBox.fromSize(size: kStoryCanvas, child: _scene(_index)),
          ),
        ),
      ),
    ),
  );

  Widget _scene(int i) {
    final recap = widget.recap;
    final emojis = context.read<InsightsProvider>().habitEmojis;
    final clock = StoryClock(_plays[i], _parts[i].seconds);
    return switch (_parts[i]) {
      StoryPart.opening => YearScene(
        clock: clock,
        year: recap.period.year,
        emojis: emojis,
      ),
      StoryPart.completed => CompletedScene(
        clock: clock,
        recap: recap,
        emojis: emojis,
      ),
      StoryPart.days => DaysScene(clock: clock, recap: recap),
      StoryPart.most => MostScene(clock: clock, top: recap.top),
      StoryPart.streak => StreakScene(clock: clock, recap: recap),
      StoryPart.perfect => PerfectScene(clock: clock, run: recap.perfectRun!),
      StoryPart.habit || StoryPart.locked => HabitScene(
        clock: clock,
        recap: recap,
        emojis: emojis,
        locked: _parts[i] == StoryPart.locked,
      ),
      StoryPart.waiting => WaitingScene(
        clock: clock,
        year: recap.period.year,
        results: _waiting,
      ),
      StoryPart.closing => YearScene(
        clock: clock,
        year: recap.period.year,
        emojis: emojis,
        closing: true,
      ),
    };
  }

  Widget _button(ColorProvider cp) {
    final loc = AppLocalizations.of(context)!;
    final part = _parts[_index];

    Widget next({required bool bare}) => NewDefaultButton.secondary(
      key: const ValueKey('next'),
      width: double.infinity,
      height: bare ? 44 : 52,
      // see-through, so that the glow isn't cut off
      color:
          bare
              ? Colors.transparent
              : cp.text.withValues(alpha: cp.isDark ? .14 : .08),
      label: loc.next,
      onPressed: () => _go(1),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child:
          _isLast
              ? NewDefaultButton.primary(
                key: const ValueKey('open'),
                width: double.infinity,
                label: loc.recapStoryOpen,
                onPressed: _finish,
              )
              : part.sells
              ? Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  NewDefaultButton.primary(
                    key: const ValueKey('unlock'),
                    width: double.infinity,
                    label:
                        part == StoryPart.locked
                            ? loc.recapStoryFindOut
                            : loc.insightsUnlockPlus,
                    onPressed: _unlock,
                  ),
                  next(bare: true),
                ],
              )
              : next(bare: false),
    );
  }
}

/// Waits until the glow has swollen.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.intro, required this.child});

  final ValueListenable<double> intro;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: intro,
    child: child,
    builder: (_, t, child) => Opacity(opacity: Bloom.card(t), child: child),
  );
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, required this.color});

  final Animation<double> value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 4,
    alignment: Alignment.centerLeft,
    decoration: ShapeDecoration(
      color: color.withValues(alpha: .16),
      shape: const StadiumBorder(),
    ),
    child: AnimatedBuilder(
      animation: value,
      builder:
          (_, _) => FractionallySizedBox(
            widthFactor: value.value,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: color,
                shape: const StadiumBorder(),
              ),
              child: const SizedBox.expand(),
            ),
          ),
    ),
  );
}
