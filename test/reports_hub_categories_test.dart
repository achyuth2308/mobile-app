import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/data/models/vehicle.dart';
import 'package:fueltracks/features/reports/reports_hub_screen.dart';
import 'package:fueltracks/providers/fleet_provider.dart';

class _TestFleetController extends FleetController {
  _TestFleetController(this._vehicles);

  final List<Vehicle> _vehicles;

  @override
  FleetState build() => FleetState(
        vehicles: _vehicles,
        isLoading: false,
      );
}

void main() {
  final Vehicle sensorVehicle = Vehicle(
    id: 'veh-sensor',
    name: 'TANKER_01',
    registrationNumber: 'AP39VB8679',
    imei: '354002391904925',
    type: 'truck',
    raw: const <String, dynamic>{
      'tankCapacity': 300,
      'metadata': <String, dynamic>{
        'hasFuelSensor': true,
        'tankSize': 300,
      },
    },
  );

  final Vehicle nonSensorVehicle = Vehicle(
    id: 'veh-manual',
    name: 'DELIVERY_02',
    registrationNumber: 'TS08UG0028',
    imei: '353691845688653',
    type: 'truck',
    raw: const <String, dynamic>{
      'metadata': <String, dynamic>{
        'isNonSensor': true,
      },
    },
  );

  Widget buildHub(List<Vehicle> vehicles, {double width = 412}) {
    return ProviderScope(
      overrides: <Override>[
        fleetProvider.overrideWith(() => _TestFleetController(vehicles)),
      ],
      child: MaterialApp(
        theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.2)),
          child: ReportsHubScreen(),
        ),
      ),
    );
  }

  for (final double screenWidth in <double>[320, 800]) {
    testWidgets(
      'ReportsHubScreen displays categories first and drills down cleanly (width=$screenWidth)',
      (WidgetTester tester) async {
        tester.view.physicalSize = Size(screenWidth, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildHub(<Vehicle>[sensorVehicle, nonSensorVehicle], width: screenWidth));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Reports'), findsOneWidget);
        expect(find.text('General Reports'), findsOneWidget);
        expect(find.text('Fuel Reports'), findsOneWidget);
        expect(find.text('Non-Sensor Fuel Reports'), findsOneWidget);
        expect(find.text('Trips Reports'), findsOneWidget);
        // Sub-reports must not be shown directly on the landing Categories page
        expect(find.text('Idle Report'), findsNothing);
        expect(find.text('KMPL Report'), findsNothing);

        // 1. Tap General Reports
        await tester.tap(find.text('General Reports'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Idle Report'), findsOneWidget);
        expect(find.text('Stoppage Report'), findsOneWidget);
        expect(find.text('Distance Report'), findsOneWidget);
        expect(find.text('Overspeed Report'), findsOneWidget);
        expect(find.text('Engine On / Off'), findsOneWidget);
        expect(find.text('Vehicle Consolidated'), findsOneWidget);
        expect(find.text('Day Report'), findsOneWidget);

        // Back to Categories
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(find.text('General Reports'), findsOneWidget);

        // 2. Tap Fuel Reports
        await tester.tap(find.text('Fuel Reports'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Fuel Analytics (Graph)'), findsOneWidget);
        expect(find.text('KMPL Report'), findsOneWidget);
        expect(find.text('LPH Report'), findsOneWidget);
        expect(find.text('Refill Report'), findsOneWidget);
        expect(find.text('Fuel Theft Report'), findsOneWidget);
        expect(find.text('Fuel Consumption Report'), findsOneWidget);
        expect(find.text('Fuel Consolidated Report'), findsOneWidget);

        // Back to Categories
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // 3. Tap Non-Sensor Fuel Reports
        await tester.tap(find.text('Non-Sensor Fuel Reports'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Non-Sensor Fuel Report'), findsOneWidget);
        expect(find.text('Manual Fuel Entry'), findsOneWidget);

        // Back to Categories
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // 4. Tap Trips Reports (Day Report moved out; Full Day Trips removed)
        await tester.ensureVisible(find.text('Trips Reports'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Trips Reports'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Automated Trips'), findsOneWidget);
        expect(find.text('Geofence Trips'), findsOneWidget);
        expect(find.text('Full Day Trips'), findsNothing);
        expect(find.text('Day Report'), findsNothing);
      },
    );
  }

  testWidgets(
    'Non-sensor-only fleet hides Fuel Reports category and allows Non-Sensor Fuel Reports',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildHub(<Vehicle>[nonSensorVehicle], width: 390));
      await tester.pumpAndSettle();

      expect(find.text('General Reports'), findsOneWidget);
      expect(find.text('Fuel Reports'), findsNothing);
      expect(find.text('Non-Sensor Fuel Reports'), findsOneWidget);
      expect(find.text('Trips Reports'), findsOneWidget);
    },
  );

  testWidgets(
    'Day Report, Vehicle Consolidated & Fuel Consolidated default to yesterday in date picker',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final DateTime now = DateTime.now();
      final DateTime yesterday = now.subtract(const Duration(days: 1));
      String fmt(DateTime d) =>
          '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      final String todayStr = fmt(now);
      final String yesterdayStr = fmt(yesterday);

      await tester.pumpWidget(buildHub(<Vehicle>[sensorVehicle], width: 412));
      await tester.pumpAndSettle();

      // Open General Reports
      await tester.tap(find.text('General Reports'));
      await tester.pumpAndSettle();

      // 1. Idle Report defaults to Today
      await tester.tap(find.text('Idle Report'));
      await tester.pumpAndSettle();
      expect(find.text(todayStr), findsNWidgets(2));
      await tester.tapAt(const Offset(10, 10)); // dismiss barrier
      await tester.pumpAndSettle();

      // 2. Day Report defaults to Yesterday
      await tester.ensureVisible(find.text('Day Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Day Report'));
      await tester.pumpAndSettle();
      expect(find.text(yesterdayStr), findsNWidgets(2));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 3. Vehicle Consolidated defaults to Yesterday
      await tester.ensureVisible(find.text('Vehicle Consolidated'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vehicle Consolidated'));
      await tester.pumpAndSettle();
      expect(find.text(yesterdayStr), findsNWidgets(2));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Back to Categories -> Fuel Reports -> Fuel Consolidated Report defaults to Yesterday
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fuel Reports'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Fuel Consolidated Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fuel Consolidated Report'));
      await tester.pumpAndSettle();
      expect(find.text(yesterdayStr), findsNWidgets(2));
    },
  );
}
