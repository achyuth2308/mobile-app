import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/geofence.dart';
import '../../data/models/report_models.dart';
import '../../data/models/vehicle.dart';
import '../../data/repositories/report_repository.dart';
import '../../providers/core_providers.dart';
import '../../providers/fleet_provider.dart';
import '../geofences/geofence_editor_sheet.dart';
import 'services/report_export_service.dart';
import 'widgets/event_card_report_view.dart';
import 'widgets/report_date_picker_dialog.dart';
import 'widgets/report_filter_bar.dart';
import 'widgets/report_table_views.dart';
import 'widgets/report_top_tabs.dart';
import 'widgets/consolidated_card_report_view.dart';
import 'widgets/distance_card_report_view.dart';
import 'widgets/overspeed_card_report_view.dart';
import 'widgets/today_distance_report_view.dart';

class ReportDetailScreen extends ConsumerStatefulWidget {
  const ReportDetailScreen({
    this.type = ReportType.trip,
    this.initialStartDate,
    this.initialEndDate,
    this.initialVehicleId,
    this.initialFromGeofenceId,
    this.initialToGeofenceId,
    this.initialMode,
    this.onBackToHub,
    super.key,
  });

  final ReportType type;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final String? initialVehicleId;
  final String? initialFromGeofenceId;
  final String? initialToGeofenceId;
  final String? initialMode;
  final VoidCallback? onBackToHub;

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  late ReportType _currentType;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _vehicleId;
  String _transitMode = 'all';
  String? _fromGeofenceId;
  String? _toGeofenceId;
  String? _singleGeofenceId;
  List<Geofence> _geofences = const <Geofence>[];
  int _speedLimit = 60;
  static const int _defaultIdleMinutes = 4;
  int _minIdleMinutes = _defaultIdleMinutes;

  ReportResult? _result;
  bool _loading = false;
  String? _error;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _currentType = widget.type;
    _vehicleId = widget.initialVehicleId;
    _transitMode = widget.initialMode ?? 'all';
    _fromGeofenceId = widget.initialFromGeofenceId;
    _toGeofenceId = widget.initialToGeofenceId;

    final DateTime now = DateTime.now();
    final bool isConsolidatedOrDaily = _currentType == ReportType.dailyTrip ||
        _currentType == ReportType.consolidated ||
        _currentType == ReportType.fuelConsolidated;
    final DateTime yesterday = now.subtract(const Duration(days: 1));
    _startDate = widget.initialStartDate ??
        (isConsolidatedOrDaily
            ? DateTime(yesterday.year, yesterday.month, yesterday.day, 0, 0, 0)
            : DateTime(now.year, now.month, now.day, 0, 0, 0));
    _endDate = widget.initialEndDate ??
        (isConsolidatedOrDaily
            ? DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59)
            : DateTime(now.year, now.month, now.day, 23, 59, 59));

    _loadGeofences();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final List<Vehicle> scopedVehicles =
          ref.read(groupScopedVehiclesProvider);

      if (_vehicleId == null || _vehicleId!.isEmpty) {
        final Vehicle? defaultVehicle = _currentType == ReportType.nonSensorFuel
            ? (scopedVehicles
                    .where((Vehicle v) => v.isNonSensorFuel)
                    .firstOrNull ??
                scopedVehicles.firstOrNull)
            : (_currentType.isFuelReport
                ? scopedVehicles.where((Vehicle v) => v.hasFuel).firstOrNull
                : scopedVehicles.firstOrNull);
        if (defaultVehicle != null) {
          setState(() {
            _vehicleId = defaultVehicle.id;
          });
          _run();
        }
        return;
      }

      final List<Vehicle> vehicles = ref.read(fleetProvider).vehicles;
      final String cleanId = _vehicleId!.trim().toLowerCase();
      final Vehicle? matched = vehicles
          .where((Vehicle v) =>
              v.id == _vehicleId ||
              v.id.toLowerCase() == cleanId ||
              v.registrationNumber.toLowerCase() == cleanId)
          .firstOrNull;
      if (matched != null) {
        _vehicleId = matched.id;
      }
      _run();
    });
  }

  Future<void> _loadGeofences() async {
    try {
      final List<Geofence> fences =
          await ref.read(geofenceRepositoryProvider).getGeofences();
      if (mounted) {
        setState(() {
          _geofences = fences;
        });
      }
    } catch (_) {}
  }

  static bool _isYesterdayDefaultType(ReportType type) =>
      type == ReportType.dailyTrip ||
      type == ReportType.consolidated ||
      type == ReportType.fuelConsolidated;

  void _applyYesterdayDefaultIfToday(ReportType type) {
    if (!_isYesterdayDefaultType(type)) return;
    final DateTime now = DateTime.now();
    if (_startDate.year == now.year &&
        _startDate.month == now.month &&
        _startDate.day == now.day) {
      final DateTime yesterday = now.subtract(const Duration(days: 1));
      _startDate = DateTime(yesterday.year, yesterday.month, yesterday.day, 0, 0, 0);
      _endDate = DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59);
    }
  }

  @override
  void didUpdateWidget(covariant ReportDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    bool shouldRun = false;

    if (oldWidget.type != widget.type) {
      _currentType = widget.type;
      _applyYesterdayDefaultIfToday(_currentType);
      shouldRun = true;
    }

    if (oldWidget.initialVehicleId != widget.initialVehicleId) {
      _vehicleId = widget.initialVehicleId;
      if (_vehicleId != null && _vehicleId!.isNotEmpty) {
        shouldRun = true;
      }
    }

    if (shouldRun) {
      setState(() {});
      _run();
    }
  }

  void _onTabChanged(ReportType newType) {
    if (_currentType == newType) return;
    setState(() {
      _currentType = newType;
      _searchController.clear();
      _searchQuery = '';
      _applyYesterdayDefaultIfToday(newType);
      _result = null;
      _error = null;
    });
    if (_vehicleId != null && _vehicleId!.isNotEmpty) {
      _run();
    }
  }

  int _runSeq = 0;

  Future<void> _run() async {
    final int runId = ++_runSeq;
    if (_vehicleId == null || _vehicleId!.isEmpty) {
      setState(() {
        _error = 'Please select a vehicle or "All Vehicles" from the dropdown.';
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final String? queryVehicleId =
          (_vehicleId == '__all__' || _vehicleId == 'all') ? null : _vehicleId;
      final repo = ref.read(reportRepositoryProvider);

      final DateTime startDay =
          DateTime(_startDate.year, _startDate.month, _startDate.day);
      final DateTime endDay =
          DateTime(_endDate.year, _endDate.month, _endDate.day);
      final int dayCount = endDay.difference(startDay).inDays + 1;
      final bool splitByDay =
          (_currentType == ReportType.consolidated ||
                  _currentType == ReportType.fuelConsolidated) &&
              dayCount > 1 &&
              dayCount <= 31;

      late final ReportResult res;
      if (splitByDay) {
        final List<ReportRow> dailyRows = <ReportRow>[];
        List<String> columns = const <String>[];

        for (int startIdx = 0; startIdx < dayCount; startIdx += 4) {
          final int endIdx =
              (startIdx + 4) < dayCount ? (startIdx + 4) : dayCount;
          final List<Future<MapEntry<({DateTime start, DateTime end}), ReportResult>>>
              batch =
              <Future<MapEntry<({DateTime start, DateTime end}), ReportResult>>>[];

          for (int i = startIdx; i < endIdx; i++) {
            final DateTime dayStart = i == 0
                ? _startDate
                : DateTime(startDay.year, startDay.month, startDay.day + i, 0, 0, 0);
            final DateTime dayEnd = i == dayCount - 1
                ? _endDate
                : DateTime(startDay.year, startDay.month, startDay.day + i, 23, 59, 59);
            batch.add(
              repo
                  .run(
                    type: _currentType,
                    start: dayStart,
                    end: dayEnd,
                    vehicleId: queryVehicleId,
                    mode: _transitMode,
                    fromGeofenceId: _fromGeofenceId,
                    toGeofenceId: _toGeofenceId,
                    geofenceId: _singleGeofenceId,
                    speedLimit: _currentType == ReportType.overspeeding
                        ? _speedLimit
                        : null,
                  )
                  .then((ReportResult r) =>
                      MapEntry<({DateTime start, DateTime end}), ReportResult>(
                        (start: dayStart, end: dayEnd),
                        r,
                      )),
            );
          }

          final List<MapEntry<({DateTime start, DateTime end}), ReportResult>>
              results = await Future.wait(batch);
          for (final MapEntry<({DateTime start, DateTime end}), ReportResult>
              entry in results) {
            if (columns.isEmpty && entry.value.columns.isNotEmpty) {
              columns = entry.value.columns;
            }
            for (final ReportRow r in entry.value.rows) {
              final String dayIso =
                  '${entry.key.start.year.toString().padLeft(4, '0')}-'
                  '${entry.key.start.month.toString().padLeft(2, '0')}-'
                  '${entry.key.start.day.toString().padLeft(2, '0')}';
              dailyRows.add(
                ReportRow(
                  cells: r.cells,
                  vehicleName: r.vehicleName,
                  timestamp: r.timestamp ?? entry.key.start,
                  distanceKm: r.distanceKm,
                  durationSeconds: r.durationSeconds,
                  speed: r.speed,
                  address: r.address,
                  latitude: r.latitude,
                  longitude: r.longitude,
                  raw: <String, dynamic>{
                    ...r.raw,
                    'date': r.raw['date'] ?? dayIso,
                    '__periodStart': entry.key.start.toIso8601String(),
                    '__periodEnd': entry.key.end.toIso8601String(),
                  },
                ),
              );
            }
          }
        }

        dailyRows.sort((ReportRow a, ReportRow b) {
          final String nameA =
              (a.vehicleName ?? a.plate ?? '').trim().toLowerCase();
          final String nameB =
              (b.vehicleName ?? b.plate ?? '').trim().toLowerCase();
          final int cmpName = nameA.compareTo(nameB);
          if (cmpName != 0) return cmpName;
          final DateTime dateA = a.date ?? a.timestamp ?? startDay;
          final DateTime dateB = b.date ?? b.timestamp ?? startDay;
          return dateA.compareTo(dateB);
        });

        res = ReportResult(
          rows: dailyRows,
          summary: ReportSummary.fromRows(dailyRows),
          columns: columns,
        );
      } else {
        res = await repo.run(
          type: _currentType,
          start: _startDate,
          end: _endDate,
          vehicleId: queryVehicleId,
          mode: _transitMode,
          fromGeofenceId: _fromGeofenceId,
          toGeofenceId: _toGeofenceId,
          geofenceId: _singleGeofenceId,
          speedLimit:
              _currentType == ReportType.overspeeding ? _speedLimit : null,
          // Trip/stoppage/overspeed counts arrive later; show the report now.
          onEnriched: (ReportResult enriched) {
            if (!mounted || runId != _runSeq) return;
            setState(() => _result = enriched);
          },
        );
      }

      if (!mounted) return;
      setState(() {
        _result = res;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load report: $e';
        _loading = false;
      });
    }
  }

  List<ReportRow> _applyReportFilters(List<ReportRow> sourceRows) {
    final List<ReportRow> nonZero =
        ReportRepository.filterZeroRecords(sourceRows, _currentType);
    if (_currentType != ReportType.idle) {
      return nonZero;
    }
    final int minSeconds = (_minIdleMinutes < 1 ? 1 : _minIdleMinutes) * 60;
    return nonZero.where((ReportRow row) {
      final String st = (row.status ?? '').toLowerCase();
      if (st.isNotEmpty && !st.contains('idle')) {
        return false;
      }
      int dur = row.idleSeconds ?? row.durationSecVal ?? 0;
      if (dur <= 0 && row.startTime != null && row.endTime != null) {
        dur = row.endTime!.difference(row.startTime!).inSeconds.abs();
      }
      return dur >= minSeconds;
    }).toList();
  }

  Future<void> _showEditIdleDurationDialog() async {
    const List<int> presets = <int>[1, 2, 4, 5, 10, 15, 30];
    final TextEditingController ctrl =
        TextEditingController(text: _minIdleMinutes.toString());
    int draft = _minIdleMinutes;

    final int? selected = await showDialog<int>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(VoidCallback) setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              title: const Row(
                children: <Widget>[
                  Icon(Icons.timelapse_rounded,
                      color: Color(0xFFD97706), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Minimum Idle Duration',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Only idle events lasting at least this long will be shown and exported.',
                      style: TextStyle(
                          fontSize: 12, color: Color(0xFF64748B), height: 1.3),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: presets.map((int mins) {
                        final bool isSel = draft == mins;
                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              draft = mins;
                              ctrl.text = mins.toString();
                            });
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSel
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Text(
                              '$mins min',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isSel
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ctrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      onChanged: (String v) {
                        final int? p = int.tryParse(v.trim());
                        if (p != null && p >= 1) {
                          setModalState(() => draft = p.clamp(1, 1440));
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Custom duration (minutes)',
                        suffixText: 'mins',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(_defaultIdleMinutes),
                  child: const Text('Reset (4m)'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final int? parsed = int.tryParse(ctrl.text.trim());
                    final int finalVal =
                        (parsed != null && parsed >= 1) ? parsed : draft;
                    Navigator.of(dialogContext).pop(finalVal.clamp(1, 1440));
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    ctrl.dispose();
    if (selected != null && mounted) {
      setState(() => _minIdleMinutes = selected);
    }
  }

  Future<void> _handleExport(String format) async {
    final ReportResult? res = _result;
    if (res == null || res.rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No report records to export.')),
      );
      return;
    }

    final List<ReportRow> validRows = _applyReportFilters(res.rows);
    final List<Vehicle> vehicles = ref.read(fleetProvider).vehicles;
    final String q = _searchQuery.trim().toLowerCase();
    final List<ReportRow> rowsToExport = q.isEmpty
        ? validRows
        : validRows.where((ReportRow row) {
            final String? vId = row.vehicleId;
            final Vehicle? v = vId != null
                ? vehicles.where((veh) => veh.id == vId).firstOrNull
                : null;
            final String vName =
                (row.vehicleName ?? v?.displayName ?? '').toLowerCase();
            final String vPlate =
                (row.plate ?? v?.registrationNumber ?? '').toLowerCase();
            final String vRawName = (v?.name ?? '').toLowerCase();
            final String org = (row.orgName ?? '').toLowerCase();
            final String driver = (row.driverName ?? '').toLowerCase();
            final String idStr = (vId ?? '').toLowerCase();

            return vName.contains(q) ||
                vPlate.contains(q) ||
                vRawName.contains(q) ||
                org.contains(q) ||
                driver.contains(q) ||
                idStr.contains(q);
          }).toList();

    if (rowsToExport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No matching records to export.')),
      );
      return;
    }

    try {
      if (format == 'csv') {
        await ReportExportService.exportCsv(
          type: _currentType,
          rows: rowsToExport,
          startDate: _startDate,
          endDate: _endDate,
        );
      } else if (format == 'excel') {
        await ReportExportService.exportExcel(
          type: _currentType,
          rows: rowsToExport,
          startDate: _startDate,
          endDate: _endDate,
        );
      } else {
        await ReportExportService.exportPdf(
          type: _currentType,
          rows: rowsToExport,
          startDate: _startDate,
          endDate: _endDate,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('${format.toUpperCase()} export downloaded successfully.'),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  bool get _isTodayDistance {
    if (_currentType != ReportType.distance) return false;
    final DateTime now = DateTime.now();
    return _startDate.year == now.year &&
        _startDate.month == now.month &&
        _startDate.day == now.day &&
        _startDate.year == _endDate.year &&
        _startDate.month == _endDate.month &&
        _startDate.day == _endDate.day;
  }

  @override
  Widget build(BuildContext context) {
    final List<Vehicle> vehicles = ref.watch(fleetProvider).vehicles;
    final ReportResult? res = _result;
    final List<ReportRow> allRows =
        _applyReportFilters(res?.rows ?? const <ReportRow>[]);
    final String q = _searchQuery.trim().toLowerCase();
    final List<ReportRow> displayRows = q.isEmpty
        ? allRows
        : allRows.where((ReportRow row) {
            final String? vId = row.vehicleId;
            final Vehicle? v = vId != null
                ? vehicles.where((veh) => veh.id == vId).firstOrNull
                : null;
            final String vName =
                (row.vehicleName ?? v?.displayName ?? '').toLowerCase();
            final String vPlate =
                (row.plate ?? v?.registrationNumber ?? '').toLowerCase();
            final String vRawName = (v?.name ?? '').toLowerCase();
            final String org = (row.orgName ?? '').toLowerCase();
            final String driver = (row.driverName ?? '').toLowerCase();
            final String idStr = (vId ?? '').toLowerCase();

            return vName.contains(q) ||
                vPlate.contains(q) ||
                vRawName.contains(q) ||
                org.contains(q) ||
                driver.contains(q) ||
                idStr.contains(q);
          }).toList();

    final int totalCount = allRows.length;
    final int displayCount = displayRows.length;

    return Scaffold(
      backgroundColor: const Color(0xFFEDF1F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDF1F7),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (widget.onBackToHub != null) {
              widget.onBackToHub!();
            } else if (context.canPop()) {
              context.pop();
            } else if (widget.initialVehicleId != null &&
                widget.initialVehicleId!.isNotEmpty) {
              context.go('/vehicle/${widget.initialVehicleId}');
            } else {
              context.go('/dashboard');
            }
          },
        ),
        title: Text(
          _currentType.label.endsWith('Report') ||
                  _currentType.label.endsWith('Trips')
              ? _currentType.label
              : '${_currentType.label} Report',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: Color(0xFF0F172A),
          ),
        ),
        elevation: 0,
        foregroundColor: const Color(0xFF0F172A),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _run,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 40),
            children: <Widget>[
              // Filter Controls Card
              ReportFilterBar(
                type: _currentType,
                startDate: _startDate,
                endDate: _endDate,
                onOpenDatePicker: _openDatePicker,
                onDateRangeChanged: (DateTime s, DateTime e) {
                  setState(() {
                    _startDate = s;
                    _endDate = e;
                  });
                  _run();
                },
                vehicleId: _vehicleId,
                onVehicleChanged: (String? vId) {
                  setState(() {
                    _vehicleId = vId;
                  });
                  _run();
                },
                onGenerate: _run,
                isLoading: _loading,
                requiresVehicle: _currentType.requiresVehicle,
                transitMode: _transitMode,
                onTransitModeChanged: (String m) {
                  setState(() => _transitMode = m);
                  _run();
                },
                fromGeofenceId: _fromGeofenceId,
                onFromGeofenceChanged: (String? id) {
                  setState(() => _fromGeofenceId = id);
                  _run();
                },
                toGeofenceId: _toGeofenceId,
                onToGeofenceChanged: (String? id) {
                  setState(() => _toGeofenceId = id);
                  _run();
                },
                singleGeofenceId: _singleGeofenceId,
                onSingleGeofenceChanged: (String? id) {
                  setState(() => _singleGeofenceId = id);
                  _run();
                },
                geofences: _geofences,
                speedLimit: _speedLimit,
                onSpeedLimitChanged: (int limit) {
                  setState(() => _speedLimit = limit);
                  _run();
                },
                minIdleMinutes: _minIdleMinutes,
                onMinIdleMinutesChanged: (int mins) {
                  setState(() => _minIdleMinutes = mins.clamp(1, 1440));
                },
              ),

              const SizedBox(height: 4),

              // Report Results Card Container
              Container(
                margin: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFF1F5F9), width: 0.8),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Table Header Bar: "Report Results (N records)" + Export Buttons
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFAFAFA),
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(16)),
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFF1F5F9)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                              const Text(
                                'Report Results',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? '($displayCount of $totalCount records)'
                                    : '($totalCount records)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _searchQuery.isNotEmpty &&
                                          displayCount == 0
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                              if (_currentType == ReportType.idle)
                                InkWell(
                                  onTap: _showEditIdleDurationDialog,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: const Color(0xFFFDE68A)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(Icons.timelapse_rounded,
                                            size: 12, color: Color(0xFFB45309)),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Min ≥ ${_minIdleMinutes}m',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        const Icon(Icons.edit_rounded,
                                            size: 11, color: Color(0xFFB45309)),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          ),
                          const SizedBox(width: 8),

                          // Download Action Button (compact colorful icon button)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: displayCount > 0
                                  ? () =>
                                      _showDownloadModal(context, displayCount)
                                  : null,
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  gradient: displayCount > 0
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFF2563EB),
                                            Color(0xFF4F46E5),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        )
                                      : null,
                                  color: displayCount > 0
                                      ? null
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: displayCount > 0
                                      ? <BoxShadow>[
                                          BoxShadow(
                                            color: const Color(0xFF2563EB)
                                                .withOpacity( 0.3),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                  border: Border.all(
                                    color: displayCount > 0
                                        ? const Color(0xFF1D4ED8)
                                        : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Icon(
                                  Icons.download_rounded,
                                  size: 19,
                                  color: displayCount > 0
                                      ? Colors.white
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // In-card Search Bar (only needed for multi-vehicle fleet-wide reports)
                    if (_vehicleId == null &&
                        !_currentType.requiresVehicle &&
                        totalCount > 0 &&
                        !_loading)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                              bottom: BorderSide(color: Color(0xFFE2E8F0))),
                        ),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText:
                                'Search by vehicle name or plate number...',
                            hintStyle: const TextStyle(
                                fontSize: 12, color: Color(0xFF94A3B8)),
                            prefixIcon: const Icon(Icons.search_rounded,
                                size: 18, color: Color(0xFF64748B)),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded,
                                        size: 16, color: Color(0xFF64748B)),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                    splashRadius: 16,
                                  )
                                : null,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: const Color(0xFF3B82F6).withOpacity( 0.35),
                                width: 1.1,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: const Color(0xFF3B82F6).withOpacity( 0.35),
                                width: 1.1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                  color: Color(0xFF2563EB), width: 1.5),
                            ),
                          ),
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF0F172A)),
                          onChanged: (String val) {
                            setState(() {
                              _searchQuery = val.trim();
                            });
                          },
                        ),
                      ),

                    // Table Body Content
                    if (_loading)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.brand),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Generating report data...',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_error != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 40, horizontal: 20),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.error_outline_rounded,
                                color: Color(0xFFDC2626), size: 36),
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _run,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Try Again'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (res == null || allRows.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 60, horizontal: 20),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF1F5F9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.search_off_rounded,
                                  color: Color(0xFF94A3B8), size: 32),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _currentType == ReportType.idle && res != null
                                  ? 'No idle events ≥ $_minIdleMinutes min${_minIdleMinutes == 1 ? '' : 's'} found.'
                                  : 'No records found matching your criteria.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _currentType == ReportType.idle && res != null
                                  ? 'Try lowering the minimum idle duration or changing the date range.'
                                  : 'Try adjusting the date range or selecting a different vehicle.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            if (_currentType == ReportType.idle &&
                                res != null) ...<Widget>[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: <Widget>[
                                  OutlinedButton.icon(
                                    onPressed: _showEditIdleDurationDialog,
                                    icon: const Icon(Icons.edit_rounded,
                                        size: 15, color: Color(0xFFB45309)),
                                    label: const Text('Edit Duration'),
                                  ),
                                  if (_minIdleMinutes != _defaultIdleMinutes)
                                    TextButton(
                                      onPressed: () => setState(() =>
                                          _minIdleMinutes =
                                              _defaultIdleMinutes),
                                      child: const Text('Reset to 4 mins'),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      )
                    else if (displayRows.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 40, horizontal: 20),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF1F5F9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.search_off_rounded,
                                  color: Color(0xFF94A3B8), size: 32),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No vehicles found matching "$_searchQuery"',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Check the vehicle name or plate, or clear the search to view all results.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.clear_rounded, size: 14),
                              label: const Text('Clear Search'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF2563EB),
                                side:
                                    const BorderSide(color: Color(0xFF93C5FD)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Padding(
                        padding: EdgeInsets.all(_isTodayDistance ? 6 : 12),
                        child: _buildTableForType(
                          _currentType,
                          ReportResult(
                            rows: displayRows,
                            summary: ReportSummary.fromRows(displayRows),
                            columns: res.columns,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openDatePicker,
        backgroundColor: const Color(0xFF1E1B4B),
        foregroundColor: Colors.white,
        tooltip: 'Change Date Range',
        child: const Icon(Icons.add_rounded, size: 28),
      ),
    );
  }

  void _openDatePicker() {
    final ReportTabMeta currentMeta = kReportTabs.where((t) => t.type == _currentType).firstOrNull ??
        ReportTabMeta(
          type: _currentType,
          category: ReportCategory.trips,
          title: _currentType.label,
          description: '',
          icon: Icons.alt_route_rounded,
          color: const Color(0xFF2563EB),
          bg: const Color(0xFFEFF6FF),
        );

    final String title = (_vehicleId != null && _vehicleId!.isNotEmpty)
        ? (ref.read(fleetProvider).vehicles.where((v) => v.id == _vehicleId).firstOrNull?.displayName ?? _currentType.label)
        : _currentType.label;

    final bool isConsolidated = _currentType == ReportType.consolidated ||
        _currentType == ReportType.fuelConsolidated;
    final DateTime now = DateTime.now();
    final DateTime yesterday = now.subtract(const Duration(days: 1));
    final DateTime maxDate = isConsolidated
        ? DateTime(yesterday.year, yesterday.month, yesterday.day)
        : DateTime(now.year, now.month, now.day);

    showReportDatePickerDialog(
      context: context,
      title: title,
      primaryColor: currentMeta.color,
      initialStart: _startDate,
      initialEnd: _endDate,
      maxDate: maxDate,
      onApply: (DateTime start, DateTime end) {
        setState(() {
          _startDate = start;
          _endDate = end;
        });
        _run();
      },
    );
  }

  Future<void> _openSetGeofenceFromStoppage(ReportRow row) async {
    double? lat = row.latitude ?? row.startLat;
    double? lng = row.longitude ?? row.startLng;

    if ((lat == null || lng == null || (lat == 0.0 && lng == 0.0)) &&
        row.address != null) {
      final RegExpMatch? m =
          RegExp(r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)')
              .firstMatch(row.address!);
      if (m != null) {
        final double? parsedLat = double.tryParse(m.group(1) ?? '');
        final double? parsedLng = double.tryParse(m.group(2) ?? '');
        if (parsedLat != null &&
            parsedLng != null &&
            parsedLat.abs() <= 90 &&
            parsedLng.abs() <= 180) {
          lat = parsedLat;
          lng = parsedLng;
        }
      }
    }

    final bool hasValidCoords =
        lat != null && lng != null && !(lat == 0.0 && lng == 0.0);
    if (!hasValidCoords) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Coordinates unavailable for this stoppage.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final List<Vehicle> vehicles = ref.read(fleetProvider).vehicles;
    String? resolvedVehicleId;
    if (row.vehicleId != null &&
        vehicles.any((Vehicle v) => v.id == row.vehicleId)) {
      resolvedVehicleId = row.vehicleId;
    } else if (_vehicleId != null &&
        _vehicleId!.isNotEmpty &&
        _vehicleId != '__all__' &&
        _vehicleId != 'all' &&
        vehicles.any((Vehicle v) => v.id == _vehicleId)) {
      resolvedVehicleId = _vehicleId;
    } else {
      final String targetName =
          (row.vehicleName ?? row.plate ?? '').trim().toLowerCase();
      if (targetName.isNotEmpty) {
        resolvedVehicleId = vehicles
            .where((Vehicle v) =>
                v.name.trim().toLowerCase() == targetName ||
                v.displayName.trim().toLowerCase() == targetName ||
                v.registrationNumber.trim().toLowerCase() == targetName)
            .firstOrNull
            ?.id;
      }
    }

    String suggestedName = 'Stoppage Zone';
    final String rawAddr = (row.address ?? '').trim();
    if (rawAddr.isNotEmpty &&
        rawAddr != 'Address unavailable' &&
        rawAddr != 'Location unavailable' &&
        !rawAddr.startsWith('http') &&
        !RegExp(r'^-?\d+(?:\.\d+)?\s*,\s*-?\d+(?:\.\d+)?$').hasMatch(rawAddr)) {
      final List<String> parts = rawAddr
          .split(',')
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList();
      final String concise = parts.take(2).join(', ');
      suggestedName =
          concise.length > 42 ? '${concise.substring(0, 39)}...' : concise;
    } else if ((row.vehicleName ?? row.plate ?? '').trim().isNotEmpty) {
      suggestedName = 'Stoppage - ${(row.vehicleName ?? row.plate!).trim()}';
    }

    final bool? created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext ctx) => GeofenceEditorSheet(
        initialLocation: LatLng(lat!, lng!),
        initialVehicleId: resolvedVehicleId,
        initialName: suggestedName,
      ),
    );

    if (created == true) {
      await _loadGeofences();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Geofence "$suggestedName" created.'),
            backgroundColor: const Color(0xFF0F766E),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Widget _buildTableForType(ReportType type, ReportResult res) {
    final bool isAll = _vehicleId == null ||
        _vehicleId!.isEmpty ||
        _vehicleId == '__all__' ||
        _vehicleId == 'all';
    final bool showVehicle = isAll;
    final Vehicle? selectedVehicle = !isAll
        ? ref
            .read(fleetProvider)
            .vehicles
            .where((v) => v.id == _vehicleId)
            .firstOrNull
        : null;

    final fleetVehicles = ref.read(fleetProvider).vehicles;
    final bool hasAnyHardwareFuel = fleetVehicles.any((v) => v.hasHardwareFuelSensor);

    if (type.isFuelReport &&
        type != ReportType.nonSensorFuel &&
        ((selectedVehicle != null && !selectedVehicle.hasHardwareFuelSensor) ||
         (selectedVehicle == null && !hasAnyHardwareFuel))) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF2F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.local_gas_station_rounded,
                  size: 36,
                  color: Color(0xFFEF4444),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No Fuel Sensor Configured',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                selectedVehicle != null
                    ? '${selectedVehicle.displayName} (${selectedVehicle.registrationNumber}) does not have calibrated fuel telematics configured.'
                    : 'No vehicles in this fleet have physical fuel sensors configured.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      );
    }

    switch (type) {
      case ReportType.trip:
        return TripReportTable(rows: res.rows, showVehicle: showVehicle);
      case ReportType.manualTrip:
        return ManualTripReportTable(rows: res.rows, showVehicle: showVehicle);
      case ReportType.distance:
        final DateTime now = DateTime.now();
        final bool isToday = _startDate.year == now.year &&
            _startDate.month == now.month &&
            _startDate.day == now.day &&
            (_startDate.year == _endDate.year &&
                _startDate.month == _endDate.month &&
                _startDate.day == _endDate.day);
        if (isToday) {
          return TodayDistanceReportView(
            rows: res.rows,
            date: _startDate,
            vehicles: ref.watch(fleetProvider).vehicles,
          );
        }
        return DistanceCardReportView(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
        );
      case ReportType.overspeeding:
        return OverspeedCardReportView(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          speedLimit: _speedLimit,
        );
      case ReportType.stoppages:
        return EventCardReportView(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          isIdle: false,
          onSetGeofence: _openSetGeofenceFromStoppage,
        );
      case ReportType.idle:
        return EventCardReportView(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          isIdle: true,
        );
      case ReportType.individual:
        return IndividualReportTable(
          rows: res.rows,
          fallbackVehicleName: selectedVehicle?.name,
          fallbackPlate:
              selectedVehicle?.registrationNumber ?? selectedVehicle?.plate,
        );
      case ReportType.consolidated:
        return ConsolidatedCardReportView(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
        );
            case ReportType.nonSensorFuel:
        return NonSensorFuelReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelConsolidated:
        return FuelConsolidatedReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelRefill:
        return FuelRefillReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelTheft:
        return FuelTheftReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelConsumption:
        return FuelConsumptionReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelKmpl:
        return FuelKmplReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.fuelLph:
        return FuelLphReportTable(
          rows: res.rows,
          startDate: _startDate,
          endDate: _endDate,
          vehicles: ref.watch(fleetProvider).vehicles,
        );
      case ReportType.geofenceTransit:
        return GeofenceTransitReportTable(
          rows: res.rows,
          showVehicle: showVehicle,
        );
      case ReportType.geofenceSinglePlace:
        return GeofenceSinglePlaceReportTable(
          rows: res.rows,
          showVehicle: showVehicle,
        );
      case ReportType.dailyTrip:
        return DailyTripReportTable(
          rows: res.rows,
          showVehicle: showVehicle,
        );
      case ReportType.ignition:
        return IgnitionReportTable(
          rows: res.rows,
          showVehicle: showVehicle,
        );
      default:
        return GenericReportTable(result: res);
    }
  }

  void _showDownloadModal(BuildContext context, int count) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withOpacity( 0.18),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Header
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(
                            bottom: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withOpacity( 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.file_download_outlined,
                              size: 20,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'Download Report',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_currentType.label} · $count records',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF64748B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                size: 20, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            splashRadius: 18,
                          ),
                        ],
                      ),
                    ),

                    // Options List
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _downloadOptionCard(
                            title: 'Excel Spreadsheet',
                            extension: 'XLSX',
                            subtitle:
                                'Formatted columns, data rows & summary metrics',
                            icon: Icons.table_view_rounded,
                            accentColor: const Color(0xFF10B981),
                            onTap: () {
                              Navigator.of(dialogContext).pop();
                              _handleExport('excel');
                            },
                          ),
                          const SizedBox(height: 10),
                          _downloadOptionCard(
                            title: 'PDF Document',
                            extension: 'PDF',
                            subtitle:
                                'Print-ready formal report with tables & headers',
                            icon: Icons.picture_as_pdf_rounded,
                            accentColor: const Color(0xFFEF4444),
                            onTap: () {
                              Navigator.of(dialogContext).pop();
                              _handleExport('pdf');
                            },
                          ),
                          const SizedBox(height: 10),
                          _downloadOptionCard(
                            title: 'CSV Data File',
                            extension: 'CSV',
                            subtitle: 'Raw tabular comma-separated values',
                            icon: Icons.insert_drive_file_rounded,
                            accentColor: const Color(0xFF0284C7),
                            onTap: () {
                              Navigator.of(dialogContext).pop();
                              _handleExport('csv');
                            },
                          ),
                        ],
                      ),
                    ),

                    // Footer hint
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border:
                            Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(Icons.shield_outlined,
                              size: 14, color: Color(0xFF94A3B8)),
                          SizedBox(width: 6),
                          Text(
                            'Generated locally from active report view',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _downloadOptionCard({
    required String title,
    required String extension,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withOpacity( 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity( 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity( 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            extension,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFFCBD5E1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
