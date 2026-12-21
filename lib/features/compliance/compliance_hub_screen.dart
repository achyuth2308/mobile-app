import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/license_tier_utils.dart';
import '../../data/models/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/fleet_provider.dart';
import 'tabs/calculators_tab.dart';
import 'tabs/drivers_tab.dart';
import 'tabs/expense_maintenance_tab.dart';
import 'tabs/party_ledger_tab.dart';
import 'tabs/trips_dispatch_tab.dart';
import 'widgets/compliance_shared.dart';

/// Full-parity 5-module mobile hub matching the Web App:
/// 1. Expense & P&L | 2. Trips & Freight | 3. Drivers | 4. Party Ledger | 5. Calculators
class ComplianceHubScreen extends ConsumerStatefulWidget {
  const ComplianceHubScreen({super.key});

  @override
  ConsumerState<ComplianceHubScreen> createState() =>
      _ComplianceHubScreenState();
}

class _ComplianceHubScreenState extends ConsumerState<ComplianceHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _selectedVehicleId = '';
  int _monthsWindow = 6;
  bool _loading = true;
  String? _error;

  Map<String, dynamic> _analytics = <String, dynamic>{};
  Map<String, dynamic> _fleetDash = <String, dynamic>{};
  List<Map<String, dynamic>> _vehiclesSummary = <Map<String, dynamic>>[];
  Map<String, dynamic> _settings = <String, dynamic>{};
  Map<String, dynamic> _lists = <String, dynamic>{};
  List<Map<String, dynamic>> _pnlRows = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _fixedCosts = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _dieselLogs = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _serviceJobs = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _tyres = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _documents = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _expenditures = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _revenues = <Map<String, dynamic>>[];

  Map<String, dynamic> _tripDash = <String, dynamic>{};
  List<Map<String, dynamic>> _trips = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _bookings = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _tripExpenses = <Map<String, dynamic>>[];

  Map<String, dynamic> _driverDash = <String, dynamic>{};
  List<Map<String, dynamic>> _drivers = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _attendance = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _advances = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _salaries = <Map<String, dynamic>>[];

  Map<String, dynamic> _partyDash = <String, dynamic>{};
  List<Map<String, dynamic>> _parties = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _bills = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _receipts = <Map<String, dynamic>>[];
  Map<String, dynamic> _ledgerSettings = <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(complianceRepositoryProvider);
      final String? vid = _selectedVehicleId.isEmpty ? null : _selectedVehicleId;
      final String curMonth = DateTime.now().toIso8601String().substring(0, 7);
      String? firstErr;
      Future<T> safe<T>(Future<T> f, T fallback) => f.catchError((Object e) {
            firstErr ??= e.toString();
            return fallback;
          });

      final List<dynamic> res = await Future.wait<dynamic>(<Future<dynamic>>[
        safe(repo.getProfitAnalytics(vehicleId: vid, months: _monthsWindow), <String, dynamic>{}),
        safe(repo.getFleetCostDashboard(vehicleId: vid), <String, dynamic>{}),
        safe(repo.listVehiclesSummary(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.getSettings(), <String, dynamic>{}),
        safe(repo.getLists(), <String, dynamic>{}),
        safe(repo.getVehiclePnL(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listFixedCosts(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listDieselLogs(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listServiceJobs(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listTyres(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listDocuments(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listExpenditures(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listRevenues(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.getTripDashboard(vehicleId: vid), <String, dynamic>{}),
        safe(repo.listTrips(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listDispatchBookings(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.listTripExpenses(vehicleId: vid), <Map<String, dynamic>>[]),
        safe(repo.getDriverDashboard(), <String, dynamic>{}),
        safe(repo.listDrivers(), <Map<String, dynamic>>[]),
        safe(repo.listAttendance(month: curMonth), <Map<String, dynamic>>[]),
        safe(repo.listAdvances(), <Map<String, dynamic>>[]),
        safe(repo.listSalaries(month: curMonth), <Map<String, dynamic>>[]),
        safe(repo.getPartyDashboard(), <String, dynamic>{}),
        safe(repo.listParties(), <Map<String, dynamic>>[]),
        safe(repo.listBills(), <Map<String, dynamic>>[]),
        safe(repo.listReceipts(), <Map<String, dynamic>>[]),
        safe(repo.getLedgerSettings(), <String, dynamic>{}),
      ]);
      if (!mounted) return;
      setState(() {
        _analytics = res[0] as Map<String, dynamic>;
        _fleetDash = res[1] as Map<String, dynamic>;
        _vehiclesSummary = res[2] as List<Map<String, dynamic>>;
        _settings = res[3] as Map<String, dynamic>;
        _lists = res[4] as Map<String, dynamic>;
        _pnlRows = res[5] as List<Map<String, dynamic>>;
        _fixedCosts = res[6] as List<Map<String, dynamic>>;
        _dieselLogs = res[7] as List<Map<String, dynamic>>;
        _serviceJobs = res[8] as List<Map<String, dynamic>>;
        _tyres = res[9] as List<Map<String, dynamic>>;
        _documents = res[10] as List<Map<String, dynamic>>;
        _expenditures = res[11] as List<Map<String, dynamic>>;
        _revenues = res[12] as List<Map<String, dynamic>>;
        _tripDash = res[13] as Map<String, dynamic>;
        _trips = res[14] as List<Map<String, dynamic>>;
        _bookings = res[15] as List<Map<String, dynamic>>;
        _tripExpenses = res[16] as List<Map<String, dynamic>>;
        _driverDash = res[17] as Map<String, dynamic>;
        _drivers = res[18] as List<Map<String, dynamic>>;
        _attendance = res[19] as List<Map<String, dynamic>>;
        _advances = res[20] as List<Map<String, dynamic>>;
        _salaries = res[21] as List<Map<String, dynamic>>;
        _partyDash = res[22] as Map<String, dynamic>;
        _parties = res[23] as List<Map<String, dynamic>>;
        _bills = res[24] as List<Map<String, dynamic>>;
        _receipts = res[25] as List<Map<String, dynamic>>;
        _ledgerSettings = res[26] as Map<String, dynamic>;
        _error = firstErr;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Vehicle> vehicles = ref.watch(fleetProvider).vehicles;
    final String? role = ref.watch(authProvider).user?.role;
    final bool allowed =
        LicenseTierUtils.hasCompliancePnlAccess(vehicles, userRole: role);

    if (!allowed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Compliance & Fleet P&L')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.lock_outline_rounded, size: 48, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'Upgrade to Standard Plus, Advanced, or Premium',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 6),
                Text(
                  'Compliance, Fleet Profit, Trips, Driver Payroll & Party Ledger are available on Standard Plus and higher plans.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Compliance & Fleet P&L',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Modern 5-Module Pill Strip (exact Web order)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: AnimatedBuilder(
              animation: _tabs,
              builder: (BuildContext context, _) {
                final List<(String, IconData)> tabMeta = <(String, IconData)>[
                  ('1. Expense & P&L', Icons.analytics_outlined),
                  ('2. Trips & Freight', Icons.local_shipping_outlined),
                  ('3. Drivers', Icons.badge_outlined),
                  ('4. Party Ledger', Icons.account_balance_wallet_outlined),
                  ('5. Calculators', Icons.calculate_outlined),
                ];
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List<Widget>.generate(tabMeta.length, (int i) {
                      final bool active = _tabs.index == i;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => _tabs.animateTo(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  tabMeta[i].$2,
                                  size: 16,
                                  color: active
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tabMeta[i].$1,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: active
                                        ? Colors.white
                                        : const Color(0xFF334155),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),
          // Compact Vehicle filter bar (shown on vehicle-scoped modules 1 & 2)
          AnimatedBuilder(
            animation: _tabs,
            builder: (BuildContext context, _) {
              if (_tabs.index >= 2) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedVehicleId,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    items: <DropdownMenuItem<String>>[
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text(
                          'All Vehicles',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      ...vehicles.map(
                        (Vehicle v) => DropdownMenuItem<String>(
                          value: v.id,
                          child: Text(
                            vehicleLabel(v),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                    onChanged: (String? val) {
                      setState(() => _selectedVehicleId = val ?? '');
                      _loadAll();
                    },
                  ),
                ),
              );
            },
          ),
          if (_error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                _error!,
                style: TextStyle(color: Colors.red.shade800, fontSize: 12),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabs,
                    children: <Widget>[
                      ExpenseMaintenanceTab(
                        repo: ref.read(complianceRepositoryProvider),
                        vehicles: vehicles,
                        selectedVehicleId: _selectedVehicleId,
                        monthsWindow: _monthsWindow,
                        onMonthsChange: (int m) {
                          setState(() => _monthsWindow = m);
                          _loadAll();
                        },
                        fleetDash: _fleetDash,
                        vehiclesSummary: _vehiclesSummary,
                        analytics: _analytics,
                        fixedCosts: _fixedCosts,
                        dieselLogs: _dieselLogs,
                        serviceJobs: _serviceJobs,
                        tyres: _tyres,
                        documents: _documents,
                        expenditures: _expenditures,
                        revenues: _revenues,
                        settings: _settings,
                        lists: _lists,
                        pnlRows: _pnlRows,
                        onRefresh: _loadAll,
                      ),
                      TripsDispatchTab(
                        repo: ref.read(complianceRepositoryProvider),
                        vehicles: vehicles,
                        selectedVehicleId: _selectedVehicleId,
                        lists: _lists,
                        tripDash: _tripDash,
                        trips: _trips,
                        bookings: _bookings,
                        tripExpenses: _tripExpenses,
                        onRefresh: _loadAll,
                      ),
                      DriversTab(
                        repo: ref.read(complianceRepositoryProvider),
                        lists: _lists,
                        driverDash: _driverDash,
                        drivers: _drivers,
                        attendance: _attendance,
                        advances: _advances,
                        salaries: _salaries,
                        onRefresh: _loadAll,
                      ),
                      PartyLedgerTab(
                        repo: ref.read(complianceRepositoryProvider),
                        partyDash: _partyDash,
                        parties: _parties,
                        bills: _bills,
                        receipts: _receipts,
                        ledgerSettings: _ledgerSettings,
                        onRefresh: _loadAll,
                      ),
                      const MobileCalculatorsTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
