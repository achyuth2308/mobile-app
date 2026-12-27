import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/network/api_client.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/data/models/vehicle.dart';
import 'package:fueltracks/features/fuel/models/fuel_telemetry_point.dart';
import 'package:fueltracks/features/fuel/screens/fuel_analytics_screen.dart';
import 'package:fueltracks/features/fuel/services/fuel_service.dart';
import 'package:fueltracks/providers/fleet_provider.dart';

class _FakeApiClient extends Fake implements ApiClient {
  _FakeApiClient(this._handler);

  final Future<dynamic> Function(String path, Map<String, dynamic>? query) _handler;

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return (await _handler(path, query)) as T;
  }
}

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

  group('FuelService backend-first analytics', () {
    test('uses backend summary, empty events, and calibrated packet fuel without recalculating refills', () async {
      final DateTime t0 = DateTime.utc(2026, 3, 27, 8, 0, 0);
      final _FakeApiClient api = _FakeApiClient((String path, Map<String, dynamic>? query) async {
        if (path == '/vehicles/veh-1/history') {
          // Intentionally include a >15L jump between two points while parked
          // to prove FuelService does NOT invent a client-side refill when
          // /reports/fuel-refill responds with [].
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'device_time': t0.toIso8601String(),
              'filtered_fuel': 100.0,
              'speed': 0.0,
              'ignition': false,
              'odometer': 1000.0,
              'latitude': 17.5,
              'longitude': 78.5,
            },
            <String, dynamic>{
              'device_time': t0.add(const Duration(minutes: 2)).toIso8601String(),
              'filtered_fuel': 122.0,
              'speed': 0.0,
              'ignition': false,
              'odometer': 1000.0,
              'latitude': 17.5,
              'longitude': 78.5,
            },
            <String, dynamic>{
              'device_time': t0.add(const Duration(hours: 1)).toIso8601String(),
              'filtered_fuel': 85.0,
              'speed': 40.0,
              'ignition': true,
              'odometer': 1045.0,
              'latitude': 17.8,
              'longitude': 78.8,
            },
          ];
        }
        if (path == '/reports/fuel-consumption') {
          return <String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'vehicle_id': 'veh-1',
                'start_fuel': 99.5,
                'end_fuel': 85.0,
                'consumption': 14.5,
                'total_refill': 0.0,
                'total_theft': 0.0,
                'distance_travelled': 45.0,
                'kmpl': 3.10,
                'lph': 14.5,
                'running_seconds': 3600,
                'idle_seconds': 0,
                'engine_on_seconds': 3600,
              },
            ],
          };
        }
        if (path == '/reports/fuel-refill') {
          return <String, dynamic>{'data': <dynamic>[]};
        }
        throw StateError('Unexpected endpoint: $path');
      });

      final FuelService service = FuelService(api);
      final FuelReportData report = await service.getFuelReport(
        vehicleId: 'veh-1',
        start: t0,
        end: t0.add(const Duration(hours: 2)),
        interval: FuelInterval.filtered,
      );

      expect(report.summary.startFuel, 99.5);
      expect(report.summary.endFuel, 85.0);
      expect(report.summary.totalFuelConsumed, 14.5);
      expect(report.summary.totalFuelFill, 0.0);
      expect(report.summary.theftDrain, 0.0);
      expect(report.summary.tripDistance, 45.0);
      expect(report.summary.kmpl, 3.10);
      expect(report.summary.lph, 14.5);
      expect(report.refuelEvents, isEmpty);
      expect(report.theftEvents, isEmpty);
      // Backend-calibrated packet fuel values preserved directly (not smoothed away)
      expect(report.points.length, 3);
      expect(report.points[1].filteredFuel, 122.0);
    });

    test('uses backend refill & theft events from /reports/fuel-refill verbatim', () async {
      final DateTime t0 = DateTime.utc(2026, 3, 27, 8, 0, 0);
      final _FakeApiClient api = _FakeApiClient((String path, Map<String, dynamic>? query) async {
        if (path == '/vehicles/veh-2/history') {
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'device_time': t0.toIso8601String(),
              'filtered_fuel': 50.0,
              'speed': 0.0,
              'ignition': false,
              'odometer': 200.0,
            },
            <String, dynamic>{
              'device_time': t0.add(const Duration(minutes: 30)).toIso8601String(),
              'filtered_fuel': 110.0,
              'speed': 0.0,
              'ignition': false,
              'odometer': 200.0,
            },
          ];
        }
        if (path == '/reports/fuel-consumption') {
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'vehicle_id': 'veh-2',
              'start_fuel': 50.0,
              'end_fuel': 110.0,
              'consumption': 5.0,
              'total_refill': 65.0,
              'total_theft': 12.0,
              'distance_travelled': 20.0,
              'kmpl': 4.0,
              'lph': 5.0,
            },
          ];
        }
        if (path == '/reports/fuel-refill') {
          return <Map<String, dynamic>>[
            <String, dynamic>{
              'vehicle_id': 'veh-2',
              'type': 'refill',
              'refill_amount': 65.0,
              'start_fuel': 50.0,
              'end_fuel': 115.0,
              'timestamp': t0.add(const Duration(minutes: 10)).toIso8601String(),
              'address': 'Highway Pump',
            },
            <String, dynamic>{
              'vehicle_id': 'veh-2',
              'type': 'theft',
              'theft_amount': 12.0,
              'start_fuel': 115.0,
              'end_fuel': 103.0,
              'timestamp': t0.add(const Duration(minutes: 25)).toIso8601String(),
              'address': 'Yard Stop',
            },
          ];
        }
        throw StateError('Unexpected endpoint: $path');
      });

      final FuelService service = FuelService(api);
      final FuelReportData report = await service.getFuelReport(
        vehicleId: 'veh-2',
        start: t0,
        end: t0.add(const Duration(hours: 1)),
      );

      expect(report.refuelEvents.length, 1);
      expect(report.refuelEvents.first['liters'], 65.0);
      expect(report.refuelEvents.first['address'], 'Highway Pump');
      expect(report.theftEvents.length, 1);
      expect(report.theftEvents.first['liters'], 12.0);
      expect(report.theftEvents.first['address'], 'Yard Stop');
      expect(report.summary.totalFuelFill, 65.0);
      expect(report.summary.theftDrain, 12.0);
    });
  });
}
