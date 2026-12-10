import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/geocoder.dart';
import '../../../data/models/report_models.dart';

/// Card-based interactive 2-screen report view for Consolidated reports.
/// - Screen 1: Vehicle summary cards (distance, running time, date range)
/// - Screen 2: Full operational summary with 2-column grid (no overflow) & locations.
class ConsolidatedCardReportView extends StatefulWidget {
  const ConsolidatedCardReportView({
    required this.rows,
    required this.startDate,
    required this.endDate,
    super.key,
  });

  final List<ReportRow> rows;
  final DateTime startDate;
  final DateTime endDate;

  @override
  State<ConsolidatedCardReportView> createState() =>
      _ConsolidatedCardReportViewState();
}

class _ConsolidatedCardReportViewState
    extends State<ConsolidatedCardReportView> {
  String? _selectedVehicle;
  late Map<String, List<ReportRow>> _groupedByVehicle;
  late List<_VehicleConsolidatedSummary> _summaries;

  static const Color _accentColor = Color(0xFF2563EB);
  static const Color _badgeBg = Color(0xFFDBEAFE);
  static const Color _badgeBorder = Color(0xFFBFDBFE);

  @override
  void initState() {
    super.initState();
    _rebuildGroups();
  }

  @override
  void didUpdateWidget(covariant ConsolidatedCardReportView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.rows, widget.rows)) {
      _rebuildGroups();
      if (_selectedVehicle != null &&
          !_groupedByVehicle.containsKey(_selectedVehicle)) {
        _selectedVehicle = null;
      }
    }
  }

  void _rebuildGroups() {
    final Map<String, List<ReportRow>> grouped = <String, List<ReportRow>>{};
    for (final ReportRow r in widget.rows) {
      final String key = (r.vehicleName ?? r.plate ?? 'Unknown Vehicle').trim();
      grouped
          .putIfAbsent(key.isEmpty ? 'Unknown Vehicle' : key, () => <ReportRow>[])
          .add(r);
    }

    final List<_VehicleConsolidatedSummary> summaries =
        grouped.entries.map((entry) {
      double totalKm = 0;
      int runningSec = 0;
      int idleSec = 0;
      for (final ReportRow r in entry.value) {
        totalKm += r.distanceKm ?? 0;
        runningSec += r.runningSeconds ?? 0;
        idleSec += r.idleSeconds ?? 0;
      }
      return _VehicleConsolidatedSummary(
        vehicleName: entry.key,
        totalKm: totalKm,
        runningSeconds: runningSec,
        idleSeconds: idleSec,
      );
    }).toList();

    summaries.sort((a, b) => b.totalKm.compareTo(a.totalKm));

    _groupedByVehicle = grouped;
    _summaries = summaries;
  }

  String _formatShortDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM').format(dt);
  }

  String _formatDurationHms(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) return '00:00:00';
    final int h = totalSeconds ~/ 3600;
    final int m = (totalSeconds % 3600) ~/ 60;
    final int s = totalSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No consolidated records found matching your criteria.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    if (_selectedVehicle != null) {
      final List<ReportRow> vehicleRows =
          _groupedByVehicle[_selectedVehicle] ?? const <ReportRow>[];
      return _buildDetailScreen(_selectedVehicle!, vehicleRows);
    }

    return _buildSummaryScreen();
  }

  Widget _buildSummaryScreen() {
    final String startStr = _formatShortDate(widget.startDate);
    final String endStr = _formatShortDate(widget.endDate);
    final String rangeLabel =
        startStr == endStr ? startStr : '$startStr – $endStr';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _summaries.length,
          itemBuilder: (BuildContext context, int index) {
            final _VehicleConsolidatedSummary item = _summaries[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedVehicle = item.vehicleName),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _badgeBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _badgeBorder),
                        ),
                        child: const Icon(
                          Icons.summarize_rounded,
                          color: _accentColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.vehicleName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: Color(0xFF0F172A),
                              ),
                              softWrap: true,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              children: <Widget>[
                                Text(
                                  'Run: ${_formatDurationHms(item.runningSeconds)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF2563EB),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Idle: ${_formatDurationHms(item.idleSeconds)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFFD97706),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              rangeLabel,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _badgeBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: _badgeBorder),
                            ),
                            child: Text(
                              '${item.totalKm.toStringAsFixed(1)} km',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: _accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 72),
      ],
    );
  }

  Widget _buildDetailScreen(String vehicleName, List<ReportRow> vehicleRows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: () => setState(() => _selectedVehicle = null),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _badgeBorder),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.arrow_back_rounded,
                  size: 18,
                  color: _accentColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vehicleName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: Color(0xFF0F172A),
                    ),
                    softWrap: true,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _badgeBorder),
                  ),
                  child: const Text(
                    'Consolidated',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: vehicleRows.length,
          itemBuilder: (BuildContext context, int index) {
            final ReportRow r = vehicleRows[index];
            final double distKm = r.distanceKm ?? 0;
            final int runSec = r.runningSeconds ?? 0;
            final int stopSec = r.stoppedSeconds ?? 0;
            final int idleSec = r.idleSeconds ?? 0;
            final int engineSec = runSec + idleSec;
            final String? fromLoc = r.fromLocation?.trim().isNotEmpty == true
                ? r.fromLocation!.trim()
                : null;
            final String? toLoc = r.toLocation?.trim().isNotEmpty == true
                ? r.toLocation!.trim()
                : null;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'OPERATIONAL SUMMARY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _buildMetricCell(
                                  'DISTANCE',
                                  '${distKm.toStringAsFixed(1)} km',
                                  const Color(0xFF059669),
                                ),
                              ),
                              Expanded(
                                child: _buildMetricCell(
                                  'RUNNING TIME',
                                  _formatDurationHms(runSec),
                                  const Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _buildMetricCell(
                                  'STOPPING TIME',
                                  _formatDurationHms(stopSec),
                                  const Color(0xFF475569),
                                ),
                              ),
                              Expanded(
                                child: _buildMetricCell(
                                  'IDLE TIME',
                                  _formatDurationHms(idleSec),
                                  const Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _buildMetricCell(
                                  'ENGINE ON',
                                  _formatDurationHms(engineSec),
                                  const Color(0xFF7C3AED),
                                ),
                              ),
                              const Expanded(child: SizedBox.shrink()),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (fromLoc != null ||
                        toLoc != null ||
                        (r.startLat != null && r.startLng != null) ||
                        (r.endLat != null && r.endLng != null)) ...<Widget>[
                      const SizedBox(height: 12),
                      const Text(
                        'LOCATION BOUNDS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (fromLoc != null)
                        _buildLocationRow(
                          Icons.trip_origin_rounded,
                          const Color(0xFF059669),
                          'From',
                          fromLoc,
                        )
                      else if (r.startLat != null && r.startLng != null)
                        _buildAsyncLocationRow(
                          Icons.trip_origin_rounded,
                          const Color(0xFF059669),
                          'From',
                          r.startLat!,
                          r.startLng!,
                        ),
                      if (toLoc != null) ...<Widget>[
                        const SizedBox(height: 6),
                        _buildLocationRow(
                          Icons.location_on_rounded,
                          const Color(0xFFDC2626),
                          'To',
                          toLoc,
                        ),
                      ] else if (r.endLat != null && r.endLng != null) ...<Widget>[
                        const SizedBox(height: 6),
                        _buildAsyncLocationRow(
                          Icons.location_on_rounded,
                          const Color(0xFFDC2626),
                          'To',
                          r.endLat!,
                          r.endLng!,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 72),
      ],
    );
  }

  Widget _buildMetricCell(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF64748B),
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildAsyncLocationRow(
    IconData icon,
    Color color,
    String label,
    double lat,
    double lng,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 13, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _CachedConsolidatedAddressText(
            label: label,
            lat: lat,
            lng: lng,
          ),
        ),
      ],
    );
  }

  Widget _buildLocationRow(
    IconData icon,
    Color color,
    String label,
    String address,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 13, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$label: $address',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF475569),
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }
}

class _VehicleConsolidatedSummary {
  const _VehicleConsolidatedSummary({
    required this.vehicleName,
    required this.totalKm,
    required this.runningSeconds,
    required this.idleSeconds,
  });

  final String vehicleName;
  final double totalKm;
  final int runningSeconds;
  final int idleSeconds;
}

class _CachedConsolidatedAddressText extends StatefulWidget {
  const _CachedConsolidatedAddressText({
    required this.label,
    required this.lat,
    required this.lng,
  });

  final String label;
  final double lat;
  final double lng;

  @override
  State<_CachedConsolidatedAddressText> createState() =>
      _CachedConsolidatedAddressTextState();
}

class _CachedConsolidatedAddressTextState
    extends State<_CachedConsolidatedAddressText> {
  static final Map<String, Future<String>> _cache = <String, Future<String>>{};
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = _getOrFetch();
  }

  @override
  void didUpdateWidget(covariant _CachedConsolidatedAddressText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lat != widget.lat || oldWidget.lng != widget.lng) {
      _future = _getOrFetch();
    }
  }

  Future<String> _getOrFetch() {
    final String key =
        '${widget.lat.toStringAsFixed(5)},${widget.lng.toStringAsFixed(5)}';
    return _cache.putIfAbsent(
      key,
      () => Geocoder.getAddress(widget.lat, widget.lng),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<String> snapshot) {
        final String text = snapshot.data?.trim().isNotEmpty == true
            ? snapshot.data!.trim()
            : '${widget.lat.toStringAsFixed(4)}, ${widget.lng.toStringAsFixed(4)}';
        return Text(
          '${widget.label}: $text',
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF475569),
          ),
          softWrap: true,
        );
      },
    );
  }
}
