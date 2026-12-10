import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/features/fuel/models/fuel_telemetry_point.dart';
import 'package:fueltracks/features/fuel/widgets/fuel_analytics_chart.dart';

void main() {
  FuelTelemetryPoint makePt(DateTime ts, double fuel, {double speed = 0, bool ign = false}) {
    return FuelTelemetryPoint(
      timestamp: ts,
      fuel: fuel,
      filteredFuel: fuel,
      speed: speed,
      odo: 100.0,
      ignition: ign,
      latitude: 17.4,
      longitude: 78.4,
    );
  }

  for (final double width in <double>[360, 800]) {
    testWidgets(
      'FuelAnalyticsChart renders hour-by-hour bottom ticks 0..9 cleanly on width=$width',
      (WidgetTester tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final DateTime day = DateTime(2026, 12, 7);
        final List<FuelTelemetryPoint> points = <FuelTelemetryPoint>[
          makePt(day.add(const Duration(minutes: 15)), 120.0),
          makePt(day.add(const Duration(hours: 1, minutes: 30)), 118.0, speed: 42, ign: true),
          makePt(day.add(const Duration(hours: 4, minutes: 45)), 112.0, speed: 55, ign: true),
          makePt(day.add(const Duration(hours: 8, minutes: 50)), 105.0, ign: false),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(12),
                child: FuelAnalyticsChart(
                  points: points,
                  startDate: day,
                  endDate: day.add(const Duration(hours: 9)),
                  showSpeed: true,
                  showEngine: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (int h = 0; h <= 9; h++) {
          expect(find.text('$h:00'), findsOneWidget);
        }
      },
    );
  }

  testWidgets(
    'FuelAnalyticsChart renders 24h range without overflow and supports tapping point',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final DateTime day = DateTime(2026, 12, 6);
      final List<FuelTelemetryPoint> points = <FuelTelemetryPoint>[
        makePt(day.add(const Duration(minutes: 10)), 180.0),
        makePt(day.add(const Duration(hours: 6, minutes: 20)), 165.0, speed: 48, ign: true),
        makePt(day.add(const Duration(hours: 15, minutes: 10)), 140.0, speed: 52, ign: true),
        makePt(day.add(const Duration(hours: 23, minutes: 40)), 132.0),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: FuelAnalyticsChart(
                points: points,
                startDate: day,
                endDate: DateTime(day.year, day.month, day.day, 23, 59, 59),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('1:00'), findsOneWidget);
      expect(find.text('5:00'), findsOneWidget);
      expect(find.text('9:00'), findsOneWidget);

      await tester.tap(find.byType(FuelAnalyticsChart));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.byType(SpeechBubbleTooltip), findsOneWidget);
    },
  );

  testWidgets(
    'FuelAnalyticsChart renders date and time ticks on 7-day range starting mid-morning',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final DateTime start = DateTime(2026, 12, 1, 10, 43);
      final DateTime end = DateTime(2026, 12, 8, 10, 43);
      final List<FuelTelemetryPoint> points = <FuelTelemetryPoint>[
        makePt(start.add(const Duration(hours: 2)), 90.0, speed: 35, ign: true),
        makePt(DateTime(2026, 12, 3, 14, 0), 220.0, speed: 42, ign: true),
        makePt(DateTime(2026, 12, 5, 9, 0), 160.0, speed: 0, ign: false),
        makePt(end.subtract(const Duration(minutes: 30)), 85.0, speed: 0, ign: false),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: FuelAnalyticsChart(
                points: points,
                startDate: start,
                endDate: end,
                tankCapacity: 440,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('02 Dec'), findsWidgets);
      expect(find.text('03 Dec'), findsWidgets);
      expect(find.text('08 Dec'), findsWidgets);
      expect(find.text('00:00'), findsWidgets);
      expect(find.text('12:00'), findsWidgets);
    },
  );

  testWidgets(
    'FuelAnalyticsChart renders date and time ticks on 2-day mobile range without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final DateTime start = DateTime(2026, 12, 6, 0, 0);
      final DateTime end = DateTime(2026, 12, 7, 23, 59, 59);
      final List<FuelTelemetryPoint> points = <FuelTelemetryPoint>[
        makePt(start.add(const Duration(hours: 1)), 200.0, speed: 40, ign: true),
        makePt(start.add(const Duration(hours: 28)), 150.0, speed: 50, ign: true),
        makePt(end.subtract(const Duration(minutes: 15)), 120.0),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: FuelAnalyticsChart(
                points: points,
                startDate: start,
                endDate: end,
                showSpeed: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('06 Dec'), findsWidgets);
      expect(find.text('07 Dec'), findsWidgets);
      expect(find.text('00:00'), findsWidgets);
      expect(find.text('12:00'), findsWidgets);
    },
  );
}
