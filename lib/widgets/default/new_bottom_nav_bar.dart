import 'package:cupertino_native_better/components/tab_bar.dart';
import 'package:cupertino_native_better/style/sf_symbol.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/pages/home_page.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';
import 'package:habitt/l10n/app_localizations.dart';

class NewBottomNavBar extends StatefulWidget {
  /// The selected tab, owned by HomePage. The bar never keeps its own copy,
  /// so the native Liquid Glass bar always receives one stable index.
  final int currentIndex;
  final ValueChanged<int>? onItemTapped;
  final bool supportsLiquidGlass;

  const NewBottomNavBar({
    super.key,
    required this.currentIndex,
    this.onItemTapped,
    required this.supportsLiquidGlass,
  });

  @override
  State<NewBottomNavBar> createState() => _NewBottomNavBarState();
}

class _NewBottomNavBarState extends State<NewBottomNavBar> {
  Locale? _lastLocale;

  List<NavItemData> _navItems = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentLocale = Localizations.localeOf(context);
    if (_navItems.isEmpty || _lastLocale != currentLocale) {
      _lastLocale = currentLocale;
      _initializeNavItems();
    }
  }

  void _initializeNavItems() {
    final loc = AppLocalizations.of(context)!;

    _navItems = [
      NavItemData(
        id: 'home',
        svgPath: "assets/images/new-svg/home.svg",
        defaultLabel: loc.home,
      ),
      NavItemData(
        id: 'habits',
        svgPath: "assets/images/new-svg/all-habits.svg",
        defaultLabel: loc.habits,
      ),
      NavItemData(
        id: 'calendar',
        svgPath: "assets/images/new-svg/calendar.svg",
        defaultLabel: loc.calendar,
      ),
      NavItemData(
        id: 'profile',
        svgPath: "assets/images/new-svg/profile.svg",
        defaultLabel: loc.profile,
      ),
    ];
  }

  Widget _buildNavItem(int index, bool isGlassFeel) {
    final cp = context.watch<ColorProvider>();

    final item = _navItems[index];
    // Use hovered index during dragging, otherwise use selected index
    final isHighlighted = widget.currentIndex == index;

    Color getItemColor() {
      if (isHighlighted) {
        return cp.main;
      }
      return cp.lightGreyText;
    }

    Color getPillColor() {
      if (isHighlighted) {
        return cp.main.withOpacity(0.1);
      }
      return Colors.transparent;
    }

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => widget.onItemTapped?.call(index),
          child: TweenAnimationBuilder<Color?>(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            tween: ColorTween(end: getPillColor()),
            builder: (context, color, _) {
              return Ink(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: color ?? getPillColor(),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _ColorMorphingIcon(
                      svgPath: item.svgPath,
                      targetColor: getItemColor(),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (
                        Widget child,
                        Animation<double> animation,
                      ) {
                        return FadeTransition(
                          opacity: animation,
                          child: SizeTransition(
                            sizeFactor: animation,
                            axis: Axis.horizontal,
                            child: child,
                          ),
                        );
                      },
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: getItemColor(),
                          fontSize: 12,
                          fontFamily: 'Satoshi',
                          fontWeight: FontWeight.w400,
                          height: 1,
                        ),
                        child: Padding(
                          key: ValueKey<String>("text_${item.id}"),
                          padding: const EdgeInsets.only(top: 4),
                          child: Align(
                            alignment: Alignment.center,
                            child: Text(
                              "${item.defaultLabel[0].toUpperCase()}${item.defaultLabel.substring(1).toLowerCase()}",
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    final platform = Theme.of(context).platform;

    if (platform == TargetPlatform.iOS && widget.supportsLiquidGlass) {
      // Same setup as coaching-app: no key, so the native UITabBar is created
      // once and only updated in place (tint, labels, theme, index). A key
      // that changed with theme/colour/locale tore the native bar down and
      // re-created it. CNTabBar takes light/dark from CupertinoTheme, so pass
      // the app's theme rather than the device setting.
      return Expanded(
        child: CupertinoTheme(
          data: CupertinoTheme.of(context).copyWith(
            brightness: cp.isDark ? Brightness.dark : Brightness.light,
          ),
          child: CNTabBar(
            tint: cp.main,
            height: widget.supportsLiquidGlass ? 100 : 88,
            iconSize: 20,
            items: [
              CNTabBarItem(label: loc.home, icon: CNSymbol('house')),
              CNTabBarItem(
                label:
                    "${loc.habits[0].toUpperCase()}${loc.habits.substring(1).toLowerCase()}",
                icon: CNSymbol('square.grid.2x2'),
              ),
              CNTabBarItem(label: loc.calendar, icon: CNSymbol('calendar')),
              CNTabBarItem(
                label: loc.profile,
                icon: CNSymbol('person.crop.circle'),
              ),
            ],
            currentIndex: widget.currentIndex,
            onTap: (index) => widget.onItemTapped?.call(index),
          ),
        ),
      );
    }

    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Expanded(
      child: Container(
        height: 95 + bottomInset,
        width: double.infinity,
        padding: EdgeInsets.only(
          top: 10,
          left: 20,
          right: 20,
          bottom: 28 + bottomInset,
        ),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: cp.border, width: 1)),
          color: cp.bg,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            _navItems.length,
            (index) => _buildNavItem(index, widget.supportsLiquidGlass),
          ),
        ),
      ),
    );
  }
}

class _ColorMorphingIcon extends StatefulWidget {
  final String svgPath;
  final Color targetColor;

  const _ColorMorphingIcon({required this.svgPath, required this.targetColor});

  @override
  State<_ColorMorphingIcon> createState() => _ColorMorphingIconState();
}

class _ColorMorphingIconState extends State<_ColorMorphingIcon> {
  Color? _oldColor;

  @override
  void didUpdateWidget(covariant _ColorMorphingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetColor != widget.targetColor) {
      _oldColor = oldWidget.targetColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(
        begin: _oldColor ?? widget.targetColor,
        end: widget.targetColor,
      ),
      duration: const Duration(milliseconds: 200),
      builder: (context, color, _) {
        return SizedBox(
          width: 28,
          height: 28,
          child: SvgPicture.asset(
            widget.svgPath,
            width: 28,
            height: 28,
            colorFilter: ColorFilter.mode(
              color ?? widget.targetColor,
              BlendMode.srcIn,
            ),
          ),
        );
      },
    );
  }
}
