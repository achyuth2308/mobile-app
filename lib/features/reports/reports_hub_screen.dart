import 'dart:async';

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
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _animatedHint = '';
  Timer? _hintTimer;
  int _hintPhraseIndex = 0;
  int _hintCharIndex = 0;
  bool _hintDeleting = false;
  bool _hintPaused = false;
  static const List<String> _hintPhrases = <String>[
    'Idle Report',
    'Stoppage Report',
    'Overspeed Report',
    'Fuel Theft Report',
    'Trips Report',
  ];

  // Recent reports (dynamic). Newest first.
  final List<String> _recentReportKeys = <String>[];
  static const int _maxRecentReports = 6;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _selectedCategory = widget.initialCategory ??
        (widget.initialType != null
            ? _categoryForType(widget.initialType!)
            : null);
    _searchController.addListener(() {
      final String next = _searchController.text.trim();
      if (next != _searchQuery) {
        setState(() {
          _searchQuery = next;
        });
      }
      _syncHintAnimation();
    });
    _searchFocusNode.addListener(_syncHintAnimation);
    _startHintAnimation();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _startHintAnimation() {
    _hintTimer?.cancel();
    _tickHint();
    _hintTimer =
        Timer.periodic(const Duration(milliseconds: 90), (_) => _tickHint());
  }

  void _tickHint() {
    if (!mounted) return;
    if (_searchFocusNode.hasFocus || _searchController.text.isNotEmpty) return;

    final String phrase = _hintPhrases[_hintPhraseIndex];

    if (!_hintDeleting && _hintCharIndex >= phrase.length) {
      if (!_hintPaused) {
        _hintPaused = true;
        setState(() {
          _animatedHint = phrase;
        });
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          _hintPaused = false;
          _hintDeleting = true;
        });
      }
      return;
    }

    if (_hintDeleting && _hintCharIndex <= 0) {
      setState(() {
        _hintDeleting = false;
        _hintPaused = false;
        _hintPhraseIndex = (_hintPhraseIndex + 1) % _hintPhrases.length;
        _animatedHint = '';
      });
      return;
    }

    setState(() {
      if (_hintDeleting) {
        _hintCharIndex--;
        if (_hintCharIndex < 0) _hintCharIndex = 0;
      } else {
        _hintCharIndex++;
        if (_hintCharIndex > phrase.length) _hintCharIndex = phrase.length;
      }
      _animatedHint = phrase.substring(0, _hintCharIndex);
    });
  }

  void _syncHintAnimation() {
    if (!mounted) return;
    final bool shouldAnimate =
        !_searchFocusNode.hasFocus && _searchController.text.isEmpty;
    if (shouldAnimate) {
      if (_hintTimer == null || !_hintTimer!.isActive) {
        _startHintAnimation();
      }
    } else {
      _hintTimer?.cancel();
      if (_animatedHint.isNotEmpty ||
          _hintCharIndex != 0 ||
          _hintDeleting ||
          _hintPaused) {
        setState(() {
          _animatedHint = '';
          _hintCharIndex = 0;
          _hintDeleting = false;
          _hintPaused = false;
        });
      }
    }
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

  // ── 1. General Reports (matches Web App Sidebar order) ─────────────────────
  static const List<_ReportItemDef> _generalReports = [
    _ReportItemDef(
      type: ReportType.distance,
      title: 'Distance Report',
      description: 'Daily odometer accumulation and total distance covered',
      icon: Icons.trending_up_rounded,
      color: Color(0xFF3B82F6),
      bg: Color(0xFFEFF6FF),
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
      type: ReportType.overspeeding,
      title: 'Overspeed Report',
      description: 'Speed threshold breaches with peak speed & locations',
      icon: Icons.speed_rounded,
      color: Color(0xFFF43F5E),
      bg: Color(0xFFFFF1F2),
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
      type: ReportType.dailyTrip,
      title: 'Day Report',
      description: '24-hour daily journey summary & day-by-day logs',
      icon: Icons.today_rounded,
      color: Color(0xFF6366F1),
      bg: Color(0xFFEEF2FF),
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
      type: ReportType.idle,
      title: 'Idle Report',
      description: 'Engine idling duration without movement (fuel waste logs)',
      icon: Icons.access_time_rounded,
      color: Color(0xFFF59E0B),
      bg: Color(0xFFFEF3C7),
    ),
  ];

  // ── 2. Fuel Reports (Sensor, Fuel Graph first + Web App Sidebar order) ──────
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
      type: ReportType.fuelRefill,
      title: 'Refill Report',
      description: 'Verified fuel intake events with volume & location stamps',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF22C55E),
      bg: Color(0xFFDCFCE7),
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
      type: ReportType.fuelTheft,
      title: 'Fuel Theft Report',
      description: 'Abrupt level drops, siphoning alerts & drain detection',
      icon: Icons.warning_amber_rounded,
      color: Color(0xFFEF4444),
      bg: Color(0xFFFEF2F2),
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

  // -- 3. Trips Reports ---------------------------------------------------------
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

  // -- 4. Non-Sensor Fuel Reports (Manual) -------------------------------------
  static const List<_ReportItemDef> _manualFuelReports = [
    _ReportItemDef(
      type: ReportType.nonSensorFuel,
      title: 'Non-Sensor Fuel Report',
      description:
          'Current fuel, fuel used, distance from entered, range & average mileage',
      icon: Icons.local_gas_station_rounded,
      color: Color(0xFF7C3AED),
      bg: Color(0xFFF5F3FF),
    ),
    _ReportItemDef(
      type: null,
      title: 'Manual Fuel Entry',
      description:
          'Log refills, baseline calibrations & odometer sync for non-sensor vehicles',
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
                        color: const Color(0xFF0284C7).withValues(alpha: 0.12),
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
                            color:
                                const Color(0xFF0284C7).withValues(alpha: 0.1),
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
        subtitle:
            'Distance, Engine On/Off, Overspeed, Stoppage, Day, Consolidated & Idle Report',
        icon: Icons.assessment_rounded,
        color: Color(0xFF2563EB),
        bg: Color(0xFFDBEAFE),
        items: _generalReports,
      ),
      if (showSensorFuelSection)
        const _ReportCategoryDef(
          category: ReportHubCategory.fuel,
          title: 'Fuel Reports',
          subtitle:
              'Fuel Analytics Graph, Refill, Consumption, KMPL, LPH, Theft & Consolidated',
          icon: Icons.local_gas_station_rounded,
          color: Color(0xFF10B981),
          bg: Color(0xFFD1FAE5),
          items: _fuelReports,
        ),
      const _ReportCategoryDef(
        category: ReportHubCategory.nonSensorFuel,
        title: 'Non-Sensor Fuel Reports',
        subtitle: 'Non-Sensor Fuel Analytics & Manual Fuel Entry Logs',
        icon: Icons.edit_note_rounded,
        color: Color(0xFF8B5CF6),
        bg: Color(0xFFEDE9FE),
        items: _manualFuelReports,
      ),
      const _ReportCategoryDef(
        category: ReportHubCategory.trips,
        title: 'Trips Reports',
        subtitle: 'Automated Trips & Geofence Corridor Trips',
        icon: Icons.alt_route_rounded,
        color: Color(0xFF4F46E5),
        bg: Color(0xFFE0E7FF),
        items: _tripsReports,
      ),
    ];
  }

  void _recordRecentReport(_ReportItemDef item) {
    final String key = item.isFuelGraph
        ? '__fuel_graph__'
        : (item.isManualFuel
            ? '__manual_fuel__'
            : (item.type?.name ?? item.title));
    _recentReportKeys.remove(key);
    _recentReportKeys.insert(0, key);
    if (_recentReportKeys.length > _maxRecentReports) {
      _recentReportKeys.removeRange(
          _maxRecentReports, _recentReportKeys.length);
    }
  }

  _ReportItemDef? _itemByRecentKey(
      String key, List<_ReportCategoryDef> categories) {
    for (final _ReportCategoryDef cat in categories) {
      for (final _ReportItemDef item in cat.items) {
        final String itemKey = item.isFuelGraph
            ? '__fuel_graph__'
            : (item.isManualFuel
                ? '__manual_fuel__'
                : (item.type?.name ?? item.title));
        if (itemKey == key) return item;
      }
    }
    return null;
  }

  void _handleReportTap(_ReportItemDef item) {
    setState(() {
      _recordRecentReport(item);
    });
    if (item.isFuelGraph) {
      _showFuelGraphVehiclePicker(context);
      return;
    }
    if (item.isManualFuel) {
      _openManualFuelEntry(context);
      return;
    }
    if (item.type == null) return;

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

    final DateTime maxDate =
        isConsolidated ? yesterdayDate : DateTime(now.year, now.month, now.day);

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

  List<_SearchResult> _filteredResults(List<_ReportCategoryDef> categories) {
    final String q = _searchQuery.toLowerCase();
    if (q.isEmpty) return const <_SearchResult>[];
    final List<_SearchResult> out = <_SearchResult>[];
    for (final _ReportCategoryDef cat in categories) {
      for (final _ReportItemDef item in cat.items) {
        final String hay =
            '${item.title} ${item.description} ${cat.title}'.toLowerCase();
        if (hay.contains(q)) {
          out.add(_SearchResult(category: cat, item: item));
        }
      }
    }
    return out;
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

    if (_selectedType != null) {
      if (_selectedType!.isFuelReport &&
          _selectedType != ReportType.nonSensorFuel &&
          !showSensorFuelSection) {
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
        ? categories.where((c) => c.category == _selectedCategory).firstOrNull
        : null;

    final int totalReports = categories.fold<int>(
        0, (int sum, _ReportCategoryDef c) => sum + c.items.length);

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
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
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
              isDark ? const Color(0xFF162036) : const Color(0xFFF5F7FA),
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
          actions: [
            IconButton(
              tooltip: 'Help',
              icon: Icon(
                Icons.help_outline_rounded,
                color:
                    isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'Tip: Search or pick a category, then choose a date range to run a report.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ],
        ),
        body: activeCategoryDef == null
            ? _buildCategoriesBody(categories, isDark, totalReports)
            : _buildCategoryItemsBody(activeCategoryDef, isDark),
      ),
    );
  }

  Widget _buildCategoriesBody(
    List<_ReportCategoryDef> categories,
    bool isDark,
    int totalReports,
  ) {
    final List<_SearchResult> searchResults = _filteredResults(categories);
    final bool searching = _searchQuery.isNotEmpty;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Text(
            'Select a category or search all $totalReports reports',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
        ),
        _buildSearchBar(isDark),
        const SizedBox(height: 12),
        _buildSummaryStrip(categories, isDark, totalReports),
        const SizedBox(height: 14),
        if (searching) ...[
          _buildSearchResults(searchResults, isDark),
        ] else ...[
          for (int i = 0; i < categories.length; i++) ...[
            _buildCategoryCard(categories[i], isDark),
            if (i < categories.length - 1) const SizedBox(height: 12),
          ],
          const SizedBox(height: 18),
          _buildQuickAccessSection(categories, isDark),
          const SizedBox(height: 14),
          _buildTipBanner(isDark),
        ],
      ],
    );
  }

  Widget _buildSearchBar(bool isDark) {
    final bool focused = _searchFocusNode.hasFocus;
    const Color accent = Color(0xFF6366F1); // indigo
    const Color accent2 = Color(0xFF06B6D4); // cyan
    final Color borderColor = focused
        ? accent
        : (isDark ? const Color(0xFF818CF8) : const Color(0xFFA5B4FC));
    final String animated =
        _animatedHint.isEmpty ? 'Idle Report' : _animatedHint;
    final String hint = (_searchQuery.isEmpty && !focused)
        ? 'Search "$animated|"'
        : 'Search reports (e.g., Theft, Overspeed, Idle...)';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF1E2648), Color(0xFF162B3A)]
              : const [Color(0xFFEEF2FF), Color(0xFFE6FAFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: focused ? 1.8 : 1.3),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(
                alpha: isDark ? 0.28 : (focused ? 0.18 : 0.12)),
            blurRadius: focused ? 18 : 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: accent2.withValues(alpha: isDark ? 0.12 : 0.07),
            blurRadius: 22,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        style: TextStyle(
          fontSize: 14,
          color: isDark ? Colors.white : const Color(0xFF0F172A),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: 13.5,
            color: isDark ? const Color(0xFF9AA9C2) : const Color(0xFF5B6F92),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color:
                focused ? accent : (isDark ? const Color(0xFFA5B4FC) : accent),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear',
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: isDark
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFF64748B),
                  ),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildSummaryStrip(
    List<_ReportCategoryDef> categories,
    bool isDark,
    int totalReports,
  ) {
    final Color border =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color labelColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);
    final Color valueColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF162036) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: _summaryCell(
                value: '$totalReports',
                label: 'Total Reports',
                valueColor: valueColor,
                labelColor: labelColor,
              ),
            ),
            VerticalDivider(width: 20, thickness: 1, color: border),
            Expanded(
              flex: 2,
              child: _summaryCell(
                value: '${categories.length}',
                label: 'Categories',
                valueColor: const Color(0xFF2563EB),
                labelColor: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCell({
    required String value,
    required String label,
    required Color valueColor,
    required Color labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: valueColor,
              height: 1.1),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 11.5, color: labelColor, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildSearchResults(List<_SearchResult> results, bool isDark) {
    if (results.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF162036) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Icon(Icons.search_off_rounded,
                color:
                    isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'No reports match "$_searchQuery". Try Theft, Overspeed, Idle, or Trips.',
                style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF162036) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Text(
                '${results.length} result${results.length == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
              ),
            ),
            const Divider(height: 1),
            for (int i = 0; i < results.length; i++) ...[
              _buildSearchResultRow(results[i], isDark),
              if (i < results.length - 1)
                Divider(
                  height: 1,
                  thickness: 0.8,
                  indent: 58,
                  endIndent: 14,
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultRow(_SearchResult result, bool isDark) {
    final _ReportItemDef item = result.item;
    final _ReportCategoryDef cat = result.category;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleReportTap(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(item.icon, size: 20, color: cat.color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: cat.color,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 20,
                  color: isDark
                      ? const Color(0xFF64748B)
                      : const Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(_ReportCategoryDef cat, bool isDark) {
    return Material(
      color: isDark ? const Color(0xFF162036) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() {
            _selectedCategory = cat.category;
          });
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A)
                    .withValues(alpha: isDark ? 0.22 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: cat.color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(cat.icon, color: cat.color, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    cat.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: false,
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
                                      horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? cat.color.withValues(alpha: 0.16)
                                        : cat.bg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${cat.items.length} Reports',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: cat.color,
                                    ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAccessSection(
      List<_ReportCategoryDef> categories, bool isDark) {
    final List<_ReportItemDef> defaults = <_ReportItemDef>[];
    for (final String key in <String>[
      '__fuel_graph__',
      ReportType.stoppages.name
    ]) {
      final _ReportItemDef? item = _itemByRecentKey(key, categories);
      if (item != null) defaults.add(item);
    }
    if (defaults.length < 2) {
      for (final _ReportCategoryDef cat in categories) {
        for (final _ReportItemDef item in cat.items) {
          if (!defaults.any((d) => d.title == item.title)) {
            defaults.add(item);
          }
          if (defaults.length == 2) break;
        }
        if (defaults.length == 2) break;
      }
    }

    final List<_ReportItemDef> recent = <_ReportItemDef>[];
    for (final String key in _recentReportKeys) {
      final _ReportItemDef? item = _itemByRecentKey(key, categories);
      if (item != null && !recent.any((r) => r.title == item.title)) {
        recent.add(item);
      }
      if (recent.length == 2) break;
    }

    final _ReportItemDef first = recent.isNotEmpty
        ? recent[0]
        : (defaults.isNotEmpty ? defaults[0] : _generalReports.first);
    final _ReportItemDef second = recent.length > 1
        ? recent[1]
        : (defaults.length > 1 ? defaults[1] : first);

    String labelFor(int index, _ReportItemDef item) {
      if (recent.isEmpty) return index == 0 ? 'Most Used' : 'Suggested';
      final int recentIndex = recent.indexWhere((r) => r.title == item.title);
      if (recentIndex == 0) return 'Recently Viewed';
      if (recentIndex == 1) return 'Previously Viewed';
      return index == 0 ? 'Most Used' : 'Suggested';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.star_rounded,
                size: 18,
                color:
                    isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Quick Access & Recent Reports',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                _searchController.clear();
                FocusScope.of(context).unfocus();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'All reports are listed below by category. Use search to jump to any report.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF2563EB),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('view-all',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _quickAccessCard(
                isDark: isDark,
                icon: first.icon,
                iconColor: first.color,
                iconBg: first.bg,
                title: first.title,
                subtitle: labelFor(0, first),
                onTap: () => _handleReportTap(first),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickAccessCard(
                isDark: isDark,
                icon: second.icon,
                iconColor: second.color,
                iconBg: second.bg,
                title: second.title,
                subtitle: labelFor(1, second),
                onTap: () => _handleReportTap(second),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quickAccessCard({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? const Color(0xFF162036) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color:
                    isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2335) : const Color(0xFFEEF2F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: 18,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF64748B),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tip: Pin your most frequently viewed reports for quick access.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color:
                    isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
              ),
            ),
          ),
        ],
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
                color: const Color(0xFF0F172A)
                    .withValues(alpha: isDark ? 0.25 : 0.04),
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
        onTap: () => _handleReportTap(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14.5),
          child: Row(
            children: [
              Icon(
                item.icon,
                size: 22,
                color: item.color,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      softWrap: true,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

class _SearchResult {
  final _ReportCategoryDef category;
  final _ReportItemDef item;
  const _SearchResult({required this.category, required this.item});
}
