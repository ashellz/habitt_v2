import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/widget_launch_handler.dart';

void main() {
  group('parse', () {
    test('home', () {
      expect(
        WidgetLaunchHandler.parse(Uri.parse('habitt://widget/home')),
        isA<WidgetLaunchHome>(),
      );
    });

    test('log with a habit, including the iOS homeWidget marker', () {
      final launch = WidgetLaunchHandler.parse(
        Uri.parse('habitt://widget/log?habit=42&homeWidget'),
      );
      expect(launch, isA<WidgetLaunchLog>());
      expect((launch as WidgetLaunchLog).habitId, 42);
    });

    test('log without a valid habit falls back to home', () {
      expect(
        WidgetLaunchHandler.parse(Uri.parse('habitt://widget/log?habit=x')),
        isA<WidgetLaunchHome>(),
      );
    });

    test('details with a habit, including the iOS homeWidget marker', () {
      final launch = WidgetLaunchHandler.parse(
        Uri.parse('habitt://widget/details?habit=1795574050137094&homeWidget'),
      );
      expect(launch, isA<WidgetLaunchDetails>());
      expect((launch as WidgetLaunchDetails).habitId, 1795574050137094);
    });

    test('details without a valid habit falls back to home', () {
      expect(
        WidgetLaunchHandler.parse(Uri.parse('habitt://widget/details')),
        isA<WidgetLaunchHome>(),
      );
      expect(
        WidgetLaunchHandler.parse(
          Uri.parse('habitt://widget/details?habit=abc'),
        ),
        isA<WidgetLaunchHome>(),
      );
    });

    test('anything else is ignored', () {
      expect(WidgetLaunchHandler.parse(null), isNull);
      expect(
        WidgetLaunchHandler.parse(Uri.parse('https://widget/home')),
        isNull,
      );
      expect(
        WidgetLaunchHandler.parse(Uri.parse('habitt://other/home')),
        isNull,
      );
      expect(WidgetLaunchHandler.parse(Uri.parse('habitt://widget/x')), isNull);
    });
  });

  group('handle', () {
    test('a log tap opens that habit for today', () {
      int? opened;
      DateTime? openedDay;
      var home = 0;
      WidgetLaunchHandler.handle(
        Uri.parse('habitt://widget/log?habit=7'),
        openHabit: (id, day) {
          opened = id;
          openedDay = day;
        },
        openHome: () => home++,
        now: () => DateTime(2026, 11, 24, 21, 15),
      );
      expect(opened, 7);
      expect(openedDay, DateTime(2026, 11, 24));
      expect(home, 0);
    });

    test('a details tap opens that habit\'s details for today', () {
      int? opened;
      DateTime? openedDay;
      WidgetLaunchHandler.handle(
        Uri.parse('habitt://widget/details?habit=9&homeWidget'),
        openHabit: (_, __) => fail('should not open Log progress'),
        openDetails: (id, day) {
          opened = id;
          openedDay = day;
        },
        openHome: () => fail('should not open home'),
        now: () => DateTime(2026, 12, 20, 23, 59),
      );
      expect(opened, 9);
      expect(openedDay, DateTime(2026, 12, 20));
    });

    test('a legacy log tap still opens the habit', () {
      int? opened;
      WidgetLaunchHandler.handle(
        Uri.parse('habitt://widget/log?habit=3&homeWidget'),
        openHabit: (id, _) => opened = id,
        openDetails: (_, __) => fail('legacy log keeps its routine'),
        openHome: () => fail('should not open home'),
      );
      expect(opened, 3);
    });

    test('a home tap opens the home page', () {
      var home = 0;
      WidgetLaunchHandler.handle(
        Uri.parse('habitt://widget/home'),
        openHabit: (_, __) => fail('should not open a habit'),
        openDetails: (_, __) => fail('should not open details'),
        openHome: () => home++,
      );
      expect(home, 1);
    });

    test('a foreign URI does nothing', () {
      WidgetLaunchHandler.handle(
        Uri.parse('https://example.com'),
        openHabit: (_, __) => fail('should not open a habit'),
        openHome: () => fail('should not open home'),
      );
    });
  });
}
