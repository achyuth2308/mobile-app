import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/data/models/vehicle.dart';
import 'package:fueltracks/features/fuel/models/fuel_telemetry_point.dart';
import 'package:fueltracks/features/fuel/screens/fuel_analytics_screen.dart';
import 'package:fueltracks/features/fuel/services/fuel_service.dart';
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

class _FakeFuelService extends Fake implements FuelService {
  _FakeFuelService(this._reportData);

  final FuelReportData _reportData;

  @override
  Future<FuelReportData> getFuelReport({
    required String vehicleId,
    required DateTime start,
    required DateTime end,
    FuelInterval interval = FuelInterval.filtered,
    Vehicle? vehicle,
    CancelToken? cancelToken,
  }) async {
    return _reportData;
  }
}

void main() {
  group('FuelReportSummary LPH calculation', () {
    test('uses unrounded engineOnHours cleanly and avoids zero/negative division', () {
      // 15 min moving (0.25 -> rounds to 0.3) + 15 min idle (0.25 -> rounds to 0.3) = 0.5h real vs 0.6h rounded
      const FuelReportSummary summary = FuelReportSummary(
        totalFuelConsumed: 10.0,
        tripDistance: 40.0,
        movingHours: 0.3,
        idleHours: 0.3,
        engineOnHours: 0.5,
      );
      expect(summary.effectiveEngineHours, closeTo(0.5, 1e-6));
      expect(summary.burnRateLph, closeTo(20.0, 1e-6));

      const FuelReportSummary fallbackSummary = FuelReportSummary(
        totalFuelConsumed: 12.0,
        movingHours: 1.5,
        idleHours: 0.5,
      );
      expect(fallbackSummary.burnRateLph, closeTo(6.0, 1e-6));

      const FuelReportSummary zeroRuntime = FuelReportSummary(
        totalFuelConsumed: 12.0,
        movingHours: 0.0,
        idleHours: 0.0,
      );
      expect(zeroRuntime.burnRateLph, 0.0);
    });

    test('calculateFromPoints excludes theft from consumed fuel and computes LPH accurately', () {
      final DateTime t0 = DateTime(2026, 12, 8, 8, 0);
      final List<FuelTelemetryPoint> pts = <FuelTelemetryPoint>[
        FuelTelemetryPoint(
          timestamp: t0,
          fuel: 100.0,
          filteredFuel: 100.0,
          normalizedFuel: 100.0,
          speed: 40.0,
          odo: 1000.0,
          ignition: true,
          latitude: 17.4,
          longitude: 78.4,
        ),
        FuelTelemetryPoint(
          timestamp: t0.add(const Duration(hours: 2)),
          fuel: 70.0,
          filteredFuel: 70.0,
          normalizedFuel: 70.0,
          speed: 45.0,
          odo: 1060.0,
          ignition: true,
          latitude: 17.6,
          longitude: 78.6,
        ),
      ];

      final FuelReportSummary summary = FuelReportSummary.calculateFromPoints(
        pts,
        backendFill: 0.0,
        backendTheft: 10.0,
        backendDistance: 60.0,
        engineOnHours: 2.0,
      );

      expect(summary.totalFuelConsumed, closeTo(20.0, 1e-6));
      expect(summary.mileageKmpl, closeTo(3.0, 1e-6));
      expect(summary.burnRateLph, closeTo(10.0, 1e-6));
    });
  });

  testWidgets(
    'Fuel Summary card shows both Mileage (KMPL) and Burn Rate (LPH) for standard vehicle',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const Vehicle truck = Vehicle(
        id: 'veh-1',
        name: 'TS08UF7689',
        registrationNumber: 'TS08UF7689',
        imei: '354002391904925',
        type: 'truck',
        raw: <String, dynamic>{
          'tankCapacity': 440,
          'metadata': <String, dynamic>{
            'hasFuelSensor': true,
            'tankSize': 440,
          },
        },
      );

      final DateTime t0 = DateTime(2026, 12, 8, 8, 0);
      final FuelReportData reportData = FuelReportData(
        points: <FuelTelemetryPoint>[
          FuelTelemetryPoint(
            timestamp: t0,
            fuel: 100.0,
            filteredFuel: 100.0,
            normalizedFuel: 100.0,
            speed: 45.0,
            odo: 1000.0,
            ignition: true,
            latitude: 17.4,
            longitude: 78.4,
          ),
          FuelTelemetryPoint(
            timestamp: t0.add(const Duration(hours: 2, minutes: 30)),
            fuel: 80.0,
            filteredFuel: 80.0,
            normalizedFuel: 80.0,
            speed: 50.0,
            odo: 1080.0,
            ignition: true,
            latitude: 17.7,
            longitude: 78.7,
          ),
        ],
        summary: FuelReportSummary(
          startDate: t0,
          endDate: t0.add(const Duration(hours: 2, minutes: 30)),
          startFuel: 100.0,
          endFuel: 80.0,
          totalFuelConsumed: 20.0,
          tripDistance: 80.0,
          kmpl: 4.0,
          lph: 8.0,
          movingHours: 2.5,
          idleHours: 0.0,
          engineOnHours: 2.5,
          startOdo: 1000.0,
          endOdo: 1080.0,
          tankSize: 440.0,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            fleetProvider.overrideWith(() => _TestFleetController(<Vehicle>[truck])),
            fuelServiceProvider.overrideWithValue(_FakeFuelService(reportData)),
          ],
          child: MaterialApp(
            theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
            home: FuelAnalyticsScreen(vehicleId: truck.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Fuel Summary'),
        300.0,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Fuel Summary'), findsOneWidget);
      expect(find.text('Mileage (KMPL)'), findsOneWidget);
      expect(find.text('4.00 km/L'), findsOneWidget);
      expect(find.text('Burn Rate (LPH)'), findsOneWidget);
      expect(find.text('8.00 L/hr'), findsOneWidget);
    },
  );
}
