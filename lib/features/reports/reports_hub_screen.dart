import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/report_models.dart';
import '../../providers/fleet_provider.dart';
import 'report_detail_screen.dart';
import 'widgets/report_date_picker_dialog.dart';

/// Reports Hub: Two-level Category -> Sub-Reports flow
/// 1. General Reports (Idle, Stoppage, Distance, Overspeed, Engine On/Off, Vehicle Consolidated, Day Report)
/// 2. Fuel Reports (Fuel Analytics Graph, KMPL, LPH, Refill, Fuel Theft, Fuel Consumption, Fuel Consolidated)
/// 3. Non-Sensor Fuel Reports (Non-Sensor Fuel Report, Manual Fuel Entry)
/// 4. Trips Reports (Automated Trips, Geofence Trips)
enum ReportHubCategory {
  general,
  fuel,
  nonSensorFuel,
  trips,
}

class ReportsHubScreen extends ConsumerStatefulWidget {
  final String? initialVehicleId;
  final ReportType? initialType;
  final String? initialFromGeofenceId;
  final String? initialToGeofenceId;
  final String? initialMode;
  final ReportHubCategory? initialCategory;

  const ReportsHubScreen({
    this.initialVehicleId,
    this.initialType,
    this.initialFromGeofenceId,
    this.initialToGeofenceId,
    this.initialMode,
    this.initialCategory,
    super.key,
  });

  @override
  ConsumerState<ReportsHubScreen> createState() => _ReportsHubScreenState();
}

class _ReportsHubScreenState extends ConsumerState<ReportsHubScreen> {
  ReportHubCategory? _selectedCategory;
  ReportType? _selectedType;
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _selectedCategory = widget.initialCategory ??
        (widget.initialType != null
            ? _categoryForType(widget.initialType!)
            : null);
  }

  @override
  void didUpdateWidget(covariant ReportsHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialType != oldWidget.initialType ||
        widget.initialCategory != oldWidget.initialCategory) {
      setState(() {
        _selectedType = widget.initialType;
        _selectedCategory = widget.initialCategory ??
            (widget.initialType != null
                ? _categoryForType(widget.initialType!)
                : null);
      });
    }
  }

  static ReportHubCategory _categoryForType(ReportType type) {
    switch (type) {
      case ReportType.fuelKmpl:
      case ReportType.fuelLph:
      case ReportType.fuelRefill:
      case ReportType.fuelTheft:
      case ReportType.fuelConsumption:
      case ReportType.fuelConsolidated:
        return ReportHubCategory.fuel;
      case ReportType.nonSensorFuel:
        return ReportHubCategory.nonSensorFuel;
      case ReportType.trip:
      case ReportType.geofenceTransit:
      case ReportType.geofenceSinglePlace:
      case ReportType.manualTrip:
        return ReportHubCategory.trips;
      default:
        return ReportHubCategory.general;
    }
  }

  // ── 1. General Reports ──────────────────────────────────────────────────────
  static const List<_ReportItemDef> _generalReports = [
    _ReportItemDef(
      type: ReportType.idle,
      title: 'Idle Report',
      description: 'Engine idling duration without movement (fuel waste logs)',
      icon: Icons.access_time_rounded,
      color: Color(0xFFF59E0B),
      bg: Color(0xFFFEF3C7),
    ),
    _ReportItemDef(
      type: ReportType.stoppages,
      title: 'Stoppage Report',
      description: 'Standstill & parking locations with exact halt durations',
      icon: Icons.pause_circle_rounded,
      color: Color(0xFFFF5722),
      bg: Color(0xFFFFEDD5),
    ),
    _ReportItemDef(
      type: ReportType.distance,
      title: 'Distance Report',
      description: 'Daily odometer accumulation and total distance covered',
      icon: Icons.trending_up_rounded,
      color: Color(0xFF3B82F6),
      bg: Color(0xFFEFF6FF),
    ),
    _ReportItemDef(
      type: ReportType.overspeeding,
      title: 'Overspeed Report',
      description: 'Speed threshold breaches with peak speed & locations',
      icon: Icons.speed_rounded,
      color: Color(0xFFF43F5E),
      bg: Color(0xFFFFF1F2),
    ),
    _ReportItemDef(
      type: ReportType.ignition,
      title: 'Engine On / Off',
      description: 'Key ignition on/off events timeline and operating hours',
      icon: Icons.power_settings_new_rounded,
      color: Color(0xFF10B981),
      bg: Color(0xFFECFDF5),
    ),
    _ReportItemDef(
      type: ReportType.consolidated,
      title: 'Vehicle Consolidated',
      description: 'Fleet-wide operational roll-up and multi-vehicle summary',
      icon: Icons.group_work_rounded,
      color: Color(0xFF8B5CF6),
      bg: Color(0xFFF5F3FF),
    ),
    _ReportItemDef(
      type: ReportType.dailyTrip,
      title: 'Day Report',
      description: '24-hour daily journey summary & day-by-day logs',
      icon: Icons.today_rounded,
      color: Color(0xFF6366F1),
      bg: Color(0xFFEEF2FF),
    ),
  ];

  // ── 2. Fuel Reports (Sensor) ────────────────────────────────────────────────
  static const List<_ReportItemDef> _fuelReports = [
    _ReportItemDef(
      type: null,
      title: 'Fuel Analytics (Graph)',
      description: 'Interactive dual-axis graph with 2-stage zoom telemetry',
      icon: Icons.show_chart_rounded,
      color: Color(0xFF0EA5E9),
      bg: Color(0xFFF0F9FF),
      isFuelGraph: true,
    ),
    _ReportItemDef(
      type: ReportType.fuelKmpl,
      title: 'KMPL Report',
      description: 'Kilometers per liter operational efficiency metric',
      icon: Icons.speed_rounded,
      color: Color(0xFF10B981),
      bg: Color(0xFFECFDF5),
    ),
    _ReportItemDef(
      type: ReportType.fuelLph,
      title: 'LPH Report',
      description: 'Liters per hour consumption rate during operations',
      icon: Icons.timelapse_rounded,
      color: Color(0xFFF59E0B),
      bg: Color(0xFFFEF3C7),
    ),
    _ReportItemDef(
      type: ReportType.fuelRefill,
      title: 'Refill Report',
      description: 'Verified fuel intake events with volume & location stamps',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF22C55E),
      bg: Color(0xFFDCFCE7),
    ),
    _ReportItemDef(
      type: ReportType.fuelTheft,
      title: 'Fuel Theft Report',
      description: 'Abrupt level drops, siphoning alerts & drain detection',
      icon: Icons.warning_amber_rounded,
      color: Color(0xFFEF4444),
      bg: Color(0xFFFEF2F2),
    ),
    _ReportItemDef(
      type: ReportType.fuelConsumption,
      title: 'Fuel Consumption Report',
      description: 'Fuel volume burned across driving vs idle intervals',
      icon: Icons.water_drop_rounded,
      color: Color(0xFF06B6D4),
      bg: Color(0xFFECFEFF),
    ),
    _ReportItemDef(
      type: ReportType.fuelConsolidated,
      title: 'Fuel Consolidated Report',
      description: 'Fleet-wide fuel telemetry roll-up and audit summary',
      icon: Icons.summarize_rounded,
      color: Color(0xFF14B8A6),
      bg: Color(0xFFF0FDFA),
    ),
  ];

  // ── 3. Trips Reports ────────────────────────────────────────────────────────
  static const List<_ReportItemDef> _tripsReports = [
    _ReportItemDef(
      type: ReportType.trip,
      title: 'Automated Trips',
      description: 'Start/end points, distance, duration & route replays',
      icon: Icons.alt_route_rounded,
      color: Color(0xFF3B82F6),
      bg: Color(0xFFEFF6FF),
    ),
    _ReportItemDef(
      type: ReportType.geofenceTransit,
      title: 'Geofence Trips',
      description: 'Entry, exit & dwell times across defined operational zones',
      icon: Icons.fence_rounded,
      color: Color(0xFF14B8A6),
      bg: Color(0xFFF0FDFA),
    ),
  ];

  // ── 4. Non-Sensor Fuel Reports (Manual) ─────────────────────────────────────
  static const List<_ReportItemDef> _manualFuelReports = [
    _ReportItemDef(
      type: ReportType.nonSensorFuel,
      title: 'Non-Sensor Fuel Report',
      description: 'Current fuel, fuel used, distance from entered, range & average mileage',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF7C3AED),
      bg: Color(0xFFF5F3FF),
    ),
    _ReportItemDef(
      type: null,
      title: 'Manual Fuel Entry',
      description: 'Log refills, baseline calibrations & odometer sync for non-sensor vehicles',
      icon: Icons.edit_note_rounded,
      color: Color(0xFF8B5CF6),
      bg: Color(0xFFF5F3FF),
      isManualFuel: true,
    ),
  ];

  void _showFuelGraphVehiclePicker(BuildContext context) {
    final fleetState = ref.read(fleetProvider);
    final fuelVehicles = fleetState.vehicles.where((v) => v.hasFuel).toList();

    if (fuelVehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('No fuel-sensor equipped vehicles found in your fleet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (widget.initialVehicleId != null &&
        fuelVehicles.any((v) => v.id == widget.initialVehicleId)) {
      context.push('/vehicle/${widget.initialVehicleId}/fuel-analytics');
      return;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E2238) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.show_chart_rounded,
                          color: Color(0xFF0284C7), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Vehicle for Fuel Graph',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Choose a vehicle with fuel sensor telemetry',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? Colors.grey.shade400
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: fuelVehicles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext _, int index) {
                      final v = fuelVehicles[index];
                      return ListTile(
                        onTap: () {
                          Navigator.of(ctx).pop();
                          context.push('/vehicle/${v.id}/fuel-analytics');
                        },
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        tileColor: isDark
                            ? const Color(0xFF262B45)
                            : const Color(0xFFF8FAFC),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.local_shipping_rounded,
                              color: Color(0xFF0284C7), size: 18),
                        ),
                        title: Text(
                          v.displayName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        subtitle: Text(
                          'Plate: ${v.plate.isNotEmpty ? v.plate : "N/A"}',
                          style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded,
                            size: 14),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openManualFuelEntry(BuildContext context) {
    final nonSensorVehicles = ref
        .read(fleetProvider)
        .vehicles
        .where((v) => v.isNonSensorFuel)
        .toList();
    if (nonSensorVehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'All vehicles in this account are calibrated with physical fuel sensors.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (widget.initialVehicleId != null &&
        nonSensorVehicles.any((v) => v.id == widget.initialVehicleId)) {
      context.push('/vehicle/${widget.initialVehicleId}/manual-fuel-entry');
    } else {
      context.push('/manual-fuel-entry');
    }
  }

  List<_ReportCategoryDef> _categories({required bool showSensorFuelSection}) {
    return <_ReportCategoryDef>[
      const _ReportCategoryDef(
        category: ReportHubCategory.general,
        title: 'General Reports',
        subtitle: 'Idle, Stoppage, Distance, Overspeed, Engine On/Off, Consolidated & Day Report',
        icon: Icons.assessment_rounded,
        color: Color(0xFF2563EB),
        bg: Color(0xFFEFF6FF),
        items: _generalReports,
      ),
      if (showSensorFuelSection)
        const _ReportCategoryDef(
          category: ReportHubCategory.fuel,
          title: 'Fuel Reports',
          subtitle: 'Fuel Analytics Graph, KMPL, LPH, Refill, Theft, Consumption & Consolidated',
          icon: Icons.local_gas_station_rounded,
          color: Color(0xFF059669),
          bg: Color(0xFFECFDF5),
          items: _fuelReports,
        ),
      const _ReportCategoryDef(
        category: ReportHubCategory.nonSensorFuel,
        title: 'Non-Sensor Fuel Reports',
        subtitle: 'Non-Sensor Fuel analytics & Manual Fuel Entry logs',
        icon: Icons.edit_note_rounded,
        color: Color(0xFF7C3AED),
        bg: Color(0xFFF5F3FF),
        items: _manualFuelReports,
      ),
      const _ReportCategoryDef(
        category: ReportHubCategory.trips,
        title: 'Trips Reports',
        subtitle: 'Automated Trips & Geofence Corridor Trips',
        icon: Icons.alt_route_rounded,
        color: Color(0xFF4F46E5),
        bg: Color(0xFFEEF2FF),
        items: _tripsReports,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final fleetState = ref.watch(fleetProvider);
    final initialVehicle = widget.initialVehicleId != null
        ? fleetState.vehicles
            .where((v) => v.id == widget.initialVehicleId)
            .firstOrNull
        : null;
    final bool showSensorFuelSection = initialVehicle != null
        ? initialVehicle.hasHardwareFuelSensor
        : fleetState.vehicles.any((v) => v.hasHardwareFuelSensor);

    // If an individual report table is selected, show ReportDetailScreen
    if (_selectedType != null) {
      if (_selectedType!.isFuelReport &&
          _selectedType != ReportType.nonSensorFuel &&
          !showSensorFuelSection) {
        // Automatically block sensor fuel reports for non-sensor customers/vehicles
        _selectedType = null;
      } else {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, dynamic result) {
            if (!didPop && mounted) {
              setState(() {
                _selectedType = null;
              });
            }
          },
          child: ReportDetailScreen(
            key: ValueKey<String>(
                '${widget.initialVehicleId}_${_selectedType!.name}_${_selectedStartDate?.millisecondsSinceEpoch}'),
            type: _selectedType!,
            initialStartDate: _selectedStartDate,
            initialEndDate: _selectedEndDate,
            initialVehicleId: widget.initialVehicleId,
            initialFromGeofenceId: widget.initialFromGeofenceId,
            initialToGeofenceId: widget.initialToGeofenceId,
            initialMode: widget.initialMode,
            onBackToHub: () {
              setState(() {
                _selectedType = null;
              });
            },
          ),
        );
      }
    }

    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final List<_ReportCategoryDef> categories =
        _categories(showSensorFuelSection: showSensorFuelSection);

    if (_selectedCategory == ReportHubCategory.fuel && !showSensorFuelSection) {
      _selectedCategory = null;
    }

    final _ReportCategoryDef? activeCategoryDef = _selectedCategory != null
        ? categories
            .where((c) => c.category == _selectedCategory)
            .firstOrNull
        : null;

    return PopScope(
      canPop: activeCategoryDef == null,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (!didPop && activeCategoryDef != null && mounted) {
          setState(() {
            _selectedCategory = null;
          });
        }
      },
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFEDF1F7),
        appBar: AppBar(
          title: Text(
            activeCategoryDef?.title ?? 'Reports',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              letterSpacing: -0.4,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          elevation: 0,
          backgroundColor:
              isDark ? const Color(0xFF162036) : const Color(0xFFEDF1F7),
          foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (activeCategoryDef != null) {
                setState(() {
                  _selectedCategory = null;
                });
              } else if (context.canPop()) {
                context.pop();
              } else {
                context.go('/dashboard');
              }
            },
          ),
        ),
        body: activeCategoryDef == null
            ? _buildCategoriesBody(categories, isDark)
            : _buildCategoryItemsBody(activeCategoryDef, isDark),
      ),
    );
  }

  Widget _buildCategoriesBody(
    List<_ReportCategoryDef> categories,
    bool isDark,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool useGrid = constraints.maxWidth >= 680;
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 48),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
              child: Text(
                'Select a report category to view available reports',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color:
                      isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ),
            if (useGrid)
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: categories.map((cat) {
                  final double cardWidth = (constraints.maxWidth - 28 - 12) / 2;
                  return SizedBox(
                    width: cardWidth,
                    child: _buildCategoryCard(cat, isDark),
                  );
                }).toList(),
              )
            else
              Column(
                children: [
                  for (int i = 0; i < categories.length; i++) ...[
                    _buildCategoryCard(categories[i], isDark),
                    if (i < categories.length - 1) const SizedBox(height: 12),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryCard(_ReportCategoryDef cat, bool isDark) {
    return Material(
      color: isDark ? const Color(0xFF162036) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          setState(() {
            _selectedCategory = cat.category;
          });
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(isDark ? 0.25 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark ? cat.color.withOpacity(0.18) : cat.bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(cat.icon, color: cat.color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            cat.title,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark
                                ? cat.color.withOpacity(0.18)
                                : cat.bg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${cat.items.length}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: cat.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      cat.subtitle,
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.35,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: isDark
                    ? const Color(0xFF64748B)
                    : const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryItemsBody(
    _ReportCategoryDef category,
    bool isDark,
  ) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 48),
      children: [
        _buildReportSection(category.title, category.items, isDark),
      ],
    );
  }

  Widget _buildReportSection(
    String title,
    List<_ReportItemDef> items,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              letterSpacing: 0.1,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF162036) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity( isDark ? 0.25 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  _buildReportRow(items[i], isDark),
                  if (i < items.length - 1)
                    Divider(
                      height: 1,
                      thickness: 0.8,
                      indent: 54,
                      endIndent: 16,
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF1F5F9),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportRow(_ReportItemDef item, bool isDark) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (item.isFuelGraph) {
            _showFuelGraphVehiclePicker(context);
          } else if (item.isManualFuel) {
            _openManualFuelEntry(context);
          } else if (item.type != null) {
            final DateTime now = DateTime.now();
            final bool isConsolidated = item.type == ReportType.consolidated ||
                item.type == ReportType.fuelConsolidated;
            final bool isYesterdayDefault =
                isConsolidated || item.type == ReportType.dailyTrip;

            final DateTime yesterday = now.subtract(const Duration(days: 1));
            final DateTime yesterdayDate =
                DateTime(yesterday.year, yesterday.month, yesterday.day);
            final DateTime defaultStart = isYesterdayDefault
                ? DateTime(yesterday.year, yesterday.month, yesterday.day, 0, 0, 0)
                : DateTime(now.year, now.month, now.day, 0, 0, 0);
            final DateTime defaultEnd = isYesterdayDefault
                ? DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59)
                : DateTime(now.year, now.month, now.day, 23, 59, 59);

            final DateTime maxDate = isConsolidated
                ? yesterdayDate
                : DateTime(now.year, now.month, now.day);

            bool isAfterDay(DateTime d, DateTime limit) =>
                DateTime(d.year, d.month, d.day).isAfter(limit);

            final DateTime initialStart = (isYesterdayDefault &&
                    (_selectedStartDate == null ||
                        isAfterDay(_selectedStartDate!, yesterdayDate)))
                ? defaultStart
                : (_selectedStartDate ?? defaultStart);
            final DateTime initialEnd = (isYesterdayDefault &&
                    (_selectedEndDate == null ||
                        isAfterDay(_selectedEndDate!, yesterdayDate)))
                ? defaultEnd
                : (_selectedEndDate ?? defaultEnd);

            showReportDatePickerDialog(
              context: context,
              title: item.title,
              primaryColor: item.color,
              initialStart: initialStart,
              initialEnd: initialEnd,
              maxDate: maxDate,
              onApply: (DateTime start, DateTime end) {
                setState(() {
                  _selectedType = item.type;
                  _selectedStartDate = start;
                  _selectedEndDate = end;
                });
              },
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14.5),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? item.color.withOpacity(0.16) : item.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  item.icon,
                  size: 20,
                  color: item.color,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.description,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color:
                    isDark ? const Color(0xFF64748B) : const Color(0xFFCBD5E1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportCategoryDef {
  final ReportHubCategory category;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bg;
  final List<_ReportItemDef> items;

  const _ReportCategoryDef({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bg,
    required this.items,
  });
}

class _ReportItemDef {
  final ReportType? type;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color bg;
  final bool isFuelGraph;
  final bool isManualFuel;

  const _ReportItemDef({
    required this.type,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.bg,
    this.isFuelGraph = false,
    this.isManualFuel = false,
  });
}
