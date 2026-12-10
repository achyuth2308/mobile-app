import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/data/models/geofence.dart';
import 'package:fueltracks/data/models/report_models.dart';
import 'package:fueltracks/data/models/vehicle.dart';
import 'package:fueltracks/data/repositories/geofence_repository.dart';
import 'package:fueltracks/data/repositories/report_repository.dart';
import 'package:fueltracks/features/reports/report_detail_screen.dart';
import 'package:fueltracks/features/reports/widgets/event_card_report_view.dart';
import 'package:fueltracks/features/reports/widgets/report_date_picker_dialog.dart';
import 'package:fueltracks/providers/core_providers.dart';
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

class _FakeReportRepository extends Fake implements ReportRepository {
  _FakeReportRepository(this._result);

  final ReportResult _result;

  @override
  Future<ReportResult> run({
    required ReportType type,
    required DateTime start,
    required DateTime end,
    String? vehicleId,
    List<String>? vehicleIds,
    String? mode,
    String? fromGeofenceId,
    String? toGeofenceId,
    String? geofenceId,
    int? speedLimit,
    CancelToken? cancelToken,
  }) async {
    return _result;
  }
}

class _FakeGeofenceRepository extends Fake implements GeofenceRepository {
  @override
  Future<List<Geofence>> getGeofences({String? vehicleId}) async =>
      const <Geofence>[];
}

void main() {
  testWidgets(
    'ReportDatePickerDialog syncs To Date to From Date when picking a single date',
    (WidgetTester tester) async {
      DateTime? appliedStart;
      DateTime? appliedEnd;
      final DateTime dec7 = DateTime(2026, 12, 7, 0, 0);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: ReportDatePickerDialog(
              title: 'Idle Report',
              primaryColor: const Color(0xFFF59E0B),
              initialStart: dec7,
              initialEnd: DateTime(2026, 12, 7, 23, 59),
              maxDate: dec7,
              onApply: (DateTime s, DateTime e) {
                appliedStart = s;
                appliedEnd = e;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially single-day 07/12/2026 shown twice
      expect(find.text('07/12/2026'), findsNWidgets(2));

      // Tap From Date and pick day 3 -> 03/12/2026
      await tester.tap(find.text('07/12/2026').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('3').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Both From Date and To Date should automatically become 03/12/2026
      expect(find.text('03/12/2026'), findsNWidgets(2));

      // Tap green checkmark to apply single-date selection
      await tester.tap(find.byIcon(Icons.check_rounded));
      await tester.pumpAndSettle();

      expect(appliedStart?.year, 2026);
      expect(appliedStart?.month, 12);
      expect(appliedStart?.day, 3);
      expect(appliedEnd?.year, 2026);
      expect(appliedEnd?.month, 12);
      expect(appliedEnd?.day, 3);
    },
  );

  for (final double width in <double>[360, 800]) {
    testWidgets(
      'Stoppage EventCardReportView shows Set Geofence on every stoppage card (width=$width)',
      (WidgetTester tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final DateTime day = DateTime(2026, 12, 7);
        final List<ReportRow> rows = <ReportRow>[
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'TRUCK_01',
            'plate': 'TS08UG0028',
            'start_time': day.add(const Duration(hours: 2)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 3)).toIso8601String(),
            'duration_sec': 3600,
            'lat': 17.4567,
            'lng': 78.5123,
            'address': 'Rampally, Medchal-Malkajgiri',
            'status': 'Parked',
          }),
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'TRUCK_01',
            'plate': 'TS08UG0028',
            'start_time': day.add(const Duration(hours: 6)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 7)).toIso8601String(),
            'duration_sec': 3600,
            'lat': 17.5001,
            'lng': 78.5502,
            'address': 'Ghatkesar, Hyderabad',
            'status': 'Parked',
          }),
        ];

        ReportRow? tappedRow;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: EventCardReportView(
                  rows: rows,
                  startDate: day,
                  endDate: DateTime(day.year, day.month, day.day, 23, 59, 59),
                  isIdle: false,
                  onSetGeofence: (ReportRow row) {
                    tappedRow = row;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap vehicle summary card to open stoppage event cards
        await tester.tap(find.text('TRUCK_01'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Set Geofence'), findsNWidgets(2));

        await tester.tap(find.text('Set Geofence').last);
        await tester.pump();
        expect(tappedRow?.address, 'Ghatkesar, Hyderabad');
      },
    );
  }

  testWidgets(
    'Idle EventCardReportView does not show Set Geofence button',
    (WidgetTester tester) async {
      final DateTime day = DateTime(2026, 12, 7);
      final List<ReportRow> rows = <ReportRow>[
        ReportRow.fromJson(<String, dynamic>{
          'vehicle_name': 'TRUCK_01',
          'start_time': day.add(const Duration(hours: 1)).toIso8601String(),
          'end_time': day.add(const Duration(hours: 1, minutes: 20)).toIso8601String(),
          'duration_sec': 1200,
          'address': 'Rampally',
          'status': 'Idle',
        }),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: EventCardReportView(
                rows: rows,
                startDate: day,
                endDate: day,
                isIdle: true,
                onSetGeofence: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('TRUCK_01'));
      await tester.pumpAndSettle();

      expect(find.text('Set Geofence'), findsNothing);
    },
  );

  testWidgets(
    'Idle Report defaults to 4 min threshold and updates instantaneously when edited',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const Vehicle truck = Vehicle(
        id: 'veh-1',
        name: 'GLIP_AP39VB8679',
        registrationNumber: 'AP39VB8679',
        imei: '354002391904925',
        type: 'truck',
      );
      final DateTime day = DateTime(2026, 12, 7);
      final ReportResult mockRes = ReportResult(
        rows: <ReportRow>[
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'GLIP_AP39VB8679',
            'start_time': day.add(const Duration(hours: 1)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 1, minutes: 1)).toIso8601String(),
            'duration_seconds': 60,
            'status': 'Idle',
          }),
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'GLIP_AP39VB8679',
            'start_time': day.add(const Duration(hours: 2)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 2, minutes: 3)).toIso8601String(),
            'duration_seconds': 180,
            'status': 'Idle',
          }),
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'GLIP_AP39VB8679',
            'start_time': day.add(const Duration(hours: 3)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 3, minutes: 4)).toIso8601String(),
            'duration_seconds': 240,
            'status': 'Idle',
          }),
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'GLIP_AP39VB8679',
            'start_time': day.add(const Duration(hours: 4)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 4, minutes: 10)).toIso8601String(),
            'duration_seconds': 600,
            'status': 'Idle',
          }),
          ReportRow.fromJson(<String, dynamic>{
            'vehicle_id': 'veh-1',
            'vehicle_name': 'GLIP_AP39VB8679',
            'start_time': day.add(const Duration(hours: 5)).toIso8601String(),
            'end_time': day.add(const Duration(hours: 5, minutes: 20)).toIso8601String(),
            'duration_seconds': 1200,
            'status': 'Parked',
          }),
        ],
        summary: const ReportSummary(),
        columns: const <String>[],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            fleetProvider.overrideWith(() => _TestFleetController(<Vehicle>[truck])),
            reportRepositoryProvider.overrideWithValue(_FakeReportRepository(mockRes)),
            geofenceRepositoryProvider.overrideWithValue(_FakeGeofenceRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.light().copyWith(splashFactory: InkRipple.splashFactory),
            home: ReportDetailScreen(
              type: ReportType.idle,
              initialVehicleId: truck.id,
              initialStartDate: day,
              initialEndDate: day.add(const Duration(hours: 23, minutes: 59)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default 4-min filter keeps only 240s and 600s Idle rows (excludes 60s, 180s, and Parked row)
      expect(tester.takeException(), isNull);
      expect(find.text('(2 records)'), findsOneWidget);
      expect(find.text('Min ≥ 4m'), findsOneWidget);
      expect(find.text('2 Idle(s)'), findsOneWidget);

      // Edit threshold to 1 min via quick-edit dialog -> all 4 Idle rows appear
      await tester.tap(find.text('Min ≥ 4m'));
      await tester.pumpAndSettle();
      expect(find.text('Minimum Idle Duration'), findsOneWidget);

      await tester.tap(find.text('1 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply').last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('(4 records)'), findsOneWidget);
      expect(find.text('Min ≥ 1m'), findsOneWidget);
      expect(find.text('4 Idle(s)'), findsOneWidget);

      // Tap 10m preset chip directly in filter bar -> only 600s Idle row stays
      await tester.tap(find.text('10m'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('(1 records)'), findsOneWidget);
      expect(find.text('Min ≥ 10m'), findsOneWidget);
      expect(find.text('1 Idle(s)'), findsOneWidget);
    },
  );
}
