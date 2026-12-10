import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/geocoder.dart';
import '../../../data/models/report_models.dart';

/// Card-based interactive 2-screen report view for Overspeeding reports.
/// - Screen 1: Vehicle summary cards (violation count, peak speed, limit, date range)
/// - Screen 2: Detailed violation cards with 2x2 metric grid & cached location.
class OverspeedCardReportView extends StatefulWidget {
  const OverspeedCardReportView({
    required this.rows,
    required this.startDate,
    required this.endDate,
    this.speedLimit,
    super.key,
  });

  final List<ReportRow> rows;
  final DateTime startDate;
  final DateTime endDate;
  final int? speedLimit;

  @override
  State<OverspeedCardReportView> createState() =>
      _OverspeedCardReportViewState();
}

class _OverspeedCardReportViewState extends State<OverspeedCardReportView> {
  String? _selectedVehicle;
  late Map<String, List<ReportRow>> _groupedByVehicle;
  late List<_VehicleOverspeedSummary> _summaries;

  static const Color _accentColor = Color(0xFFDC2626);
  static const Color _badgeBg = Color(0xFFFEE2E2);
  static const Color _badgeBorder = Color(0xFFFECACA);

  @override
  void initState() {
    super.initState();
    _rebuildGroups();
  }

  @override
  void didUpdateWidget(covariant OverspeedCardReportView oldWidget) {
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

    final List<_VehicleOverspeedSummary> summaries = grouped.entries.map((entry) {
      double peakSpeed = 0;
      String? plate;
      for (final ReportRow r in entry.value) {
        final double spd = r.speed ?? 0;
        if (spd > peakSpeed) peakSpeed = spd;
        plate ??= r.plate;
      }
      return _VehicleOverspeedSummary(
        vehicleName: entry.key,
        plate: plate,
        violationCount: entry.value.length,
        peakSpeed: peakSpeed,
      );
    }).toList();

    summaries.sort((a, b) => b.violationCount.compareTo(a.violationCount));

    _groupedByVehicle = grouped;
    _summaries = summaries;
  }

  String _formatShortDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM').format(dt);
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd-MM-yyyy HH:mm:ss').format(dt);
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
            'No overspeeding violations found matching your criteria.',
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
    final String rangeLabel =
        '${_formatShortDate(widget.startDate)} – ${_formatShortDate(widget.endDate)}';
    final int limit = widget.speedLimit ?? 60;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _summaries.length,
          itemBuilder: (BuildContext context, int index) {
            final _VehicleOverspeedSummary item = _summaries[index];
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
                          Icons.speed_rounded,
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
                              runSpacing: 4,
                              children: <Widget>[
                                Text(
                                  'Peak: ${item.peakSpeed.toStringAsFixed(0)} km/h',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                                Text(
                                  'Limit: $limit km/h',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF64748B),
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
                              '${item.violationCount} ${item.violationCount == 1 ? 'Violation' : 'Violations'}',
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
    final int limit = widget.speedLimit ?? 60;
    double peakSpeed = 0;
    for (final ReportRow r in vehicleRows) {
      final double spd = r.speed ?? 0;
      if (spd > peakSpeed) peakSpeed = spd;
    }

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
              color: const Color(0xFFFEF2F2),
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
                      fontSize: 13.5,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _badgeBorder),
                  ),
                  child: Text(
                    '${vehicleRows.length} • Peak ${peakSpeed.toStringAsFixed(0)} km/h',
                    style: const TextStyle(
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
            final double maxSpd = r.speed ?? 0;
            final double overLimit = (maxSpd - limit) > 0 ? (maxSpd - limit) : 0;
            final int durSec = r.durationSecVal ?? r.durationSeconds ?? 0;
            final double distKm = r.distanceKm ?? 0;
            final String? rawAddress = r.fromLocation?.trim().isNotEmpty == true
                ? r.fromLocation!.trim()
                : null;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _badgeBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _badgeBorder),
                          ),
                          child: Text(
                            '#${index + 1}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              color: _accentColor,
                            ),
                          ),
                        ),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.access_time_rounded,
                              size: 13,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatDateTime(r.startTime ?? r.timestamp),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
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
                                  label: 'MAX SPEED',
                                  value: '${maxSpd.toStringAsFixed(0)} km/h',
                                  color: const Color(0xFFDC2626),
                                ),
                              ),
                              Expanded(
                                child: _buildMetricCell(
                                  label: 'OVER LIMIT',
                                  value: '+${overLimit.toStringAsFixed(0)} km/h',
                                  color: const Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _buildMetricCell(
                                  label: 'DURATION',
                                  value: _formatDurationHms(durSec),
                                  color: const Color(0xFF7C3AED),
                                ),
                              ),
                              Expanded(
                                child: _buildMetricCell(
                                  label: 'DISTANCE',
                                  value: '${distKm.toStringAsFixed(1)} km',
                                  color: const Color(0xFF059669),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (rawAddress != null ||
                        (r.latitude != null && r.longitude != null)) ...<Widget>[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.location_on_rounded,
                              size: 14,
                              color: Color(0xFF059669),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: rawAddress != null
                                ? Text(
                                    rawAddress,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF475569),
                                    ),
                                    softWrap: true,
                                  )
                                : _CachedAddressText(
                                    lat: r.latitude!,
                                    lng: r.longitude!,
                                  ),
                          ),
                        ],
                      ),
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

  Widget _buildMetricCell({
    required String label,
    required String value,
    required Color color,
  }) {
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
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _VehicleOverspeedSummary {
  const _VehicleOverspeedSummary({
    required this.vehicleName,
    required this.plate,
    required this.violationCount,
    required this.peakSpeed,
  });

  final String vehicleName;
  final String? plate;
  final int violationCount;
  final double peakSpeed;
}

class _CachedAddressText extends StatefulWidget {
  const _CachedAddressText({required this.lat, required this.lng});

  final double lat;
  final double lng;

  @override
  State<_CachedAddressText> createState() => _CachedAddressTextState();
}

class _CachedAddressTextState extends State<_CachedAddressText> {
  static final Map<String, Future<String>> _cache = <String, Future<String>>{};
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = _getOrFetch();
  }

  @override
  void didUpdateWidget(covariant _CachedAddressText oldWidget) {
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
          text,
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
