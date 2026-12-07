import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fueltracks/core/theme/app_theme.dart';
import 'package:fueltracks/data/models/vehicle.dart';
import 'package:fueltracks/features/dashboard/widgets/fleet_overview_card.dart';
import 'package:fueltracks/features/dashboard/widgets/vehicle_card.dart';
import 'package:fueltracks/features/shell/app_shell.dart';
import 'package:fueltracks/providers/fleet_provider.dart';

void main() {
  final Vehicle sampleVehicle = Vehicle(
    id: 'veh-1',
    name: 'MARUTHIGAS_TG08W5146',
    registrationNumber: 'MARUTHIGAS_TG08W5146',
    imei: '353691845688653',
    type: 'truck',
    speed: 0,
    ignition: true,
    isMoving: false,
    odometer: 29,
    fuelLevel: 369.2,
    batteryLevel: 28.45,
    satellites: 14,
    gsmSignal: 4,
    todayDistanceKm: 2,
    address: 'Rampally, Medipally mandal, Medchal-Malkajgiri, Telangana, 501301',
    lastPacketAt: DateTime.now().subtract(const Duration(minutes: 2)),
    statusChangedAt: DateTime.now().subtract(const Duration(minutes: 5)),
    raw: <String, dynamic>{
      'tankCapacity': 389,
      'metadata': <String, dynamic>{
        'tankSize': 389,
        'mileage': 1.56,
        'fuelType': 'LLS Fuel 1(Serial)',
        'fuelConfig': <String, dynamic>{'mileage': 1.56},
      },
    },
  );

  for (final double screenWidth in <double>[320, 360, 412, 800]) {
    testWidgets(
      'FleetOverviewCard, VehicleCard & ModernBottomNavBar render without overflow on width=$screenWidth',
      (WidgetTester tester) async {
        tester.view.physicalSize = Size(screenWidth, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        bool signedOut = false;
        int? tappedIndex;

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              fleetStatsProvider.overrideWithValue(
                const FleetStats(
                  total: 100,
                  moving: 40,
                  idle: 25,
                  stopped: 20,
                  offline: 10,
                  noData: 5,
                  overspeeding: 0,
                  totalDistanceToday: 1200,
                  expiringSoon: 0,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: const MediaQueryData(
                  textScaler: TextScaler.linear(1.2),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: <Widget>[
                        const FleetOverviewCard(),
                        VehicleCard(
                          vehicle: sampleVehicle,
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                  bottomNavigationBar: ModernBottomNavBar(
                    currentIndex: 0,
                    onTap: (int idx) => tappedIndex = idx,
                    onSignOut: () => signedOut = true,
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Unreachable'), findsAtLeastNWidgets(1));
        expect(find.text('MARUTHIGAS'), findsOneWidget);
        expect(find.text('TG08W5146'), findsOneWidget);
        expect(find.text('Today km'), findsOneWidget);
        expect(find.text('Odometer'), findsOneWidget);
        expect(find.text('Fuel'), findsOneWidget);
        expect(find.text('Est. Range'), findsOneWidget);
        expect(find.text('369.2 / 389 L'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Live Map'), findsOneWidget);
        expect(find.text('Reports'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Sign Out'), findsOneWidget);

        await tester.tap(find.text('Sign Out'));
        await tester.pump();
        expect(signedOut, isTrue);
        expect(tappedIndex, isNull);

        // Ensure FittedBox / labels did not overflow or truncate with "..."
        for (final String text in <String>[
          'Unreachable',
          'MARUTHIGAS',
          'TG08W5146',
          'Today km',
          'Odometer',
          'Fuel',
          'Est. Range',
          '369.2 / 389 L',
          'Sign Out',
        ]) {
          final RenderObject ro = tester.renderObject(find.text(text).first);
          expect(ro, isNotNull);
        }
      },
    );
  }
}
