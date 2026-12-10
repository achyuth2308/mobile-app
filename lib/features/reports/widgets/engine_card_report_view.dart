import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/geocoder.dart';
import '../../../data/models/report_models.dart';

/// Card-based interactive 2-screen report view for Engine On/Off reports.
/// - Screen 1: Vehicle summary cards (total engine-on duration, session count, date range)
/// - Screen 2: Individual Engine On/Off session cards with full address & no clipping.
class EngineCardReportView extends StatefulWidget {
  const EngineCardReportView({
    required this.rows,
    required this.startDate,
    required this.endDate,
    super.key,
  });

  final List<ReportRow> rows;
  final DateTime startDate;
  final DateTime endDate;

  @override
  State<EngineCardReportView> createState() => _EngineCardReportViewState();
}

class _EngineCardReportViewState extends State<EngineCardReportView> {
  String? _selectedVehicle;
  late Map<String, List<ReportRow>> _groupedByVehicle;
  late List<_VehicleEngineSummary> _summaries;

  static const Color _accentColor = Color(0xFFD97706);
  static const Color _badgeBg = Color(0xFFFEF3C7);
  static const Color _badgeBorder = Color(0xFFFDE68A);

  @override
  void initState() {
    super.initState();
    _rebuildGroups();
  }

  @override
  void didUpdateWidget(covariant EngineCardReportView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.rows, widget.rows)) {
      _rebuildGroups();
      if (_selectedVehicle != null &&
          !_groupedByVehicle.containsKey(_selectedVehicle)) {
        _selectedVehicle = null;
      }
    }
  }

  int _rowDurationSec(ReportRow r) {
    int dur = r.durationSecVal ?? r.durationSeconds ?? 0;
    if (dur <= 0 && r.startTime != null && r.endTime != null) {
      dur = r.endTime!.difference(r.startTime!).inSeconds;
    }
    return dur > 0 ? dur : 0;
  }

  void _rebuildGroups() {
    final Map<String, List<ReportRow>> grouped = <String, List<ReportRow>>{};
    for (final ReportRow r in widget.rows) {
      final String key = (r.vehicleName ?? r.plate ?? 'Unknown Vehicle').trim();
      grouped
          .putIfAbsent(key.isEmpty ? 'Unknown Vehicle' : key, () => <ReportRow>[])
          .add(r);
    }

    final List<_VehicleEngineSummary> summaries = grouped.entries.map((entry) {
      int totalSec = 0;
      bool hasRunning = false;
      for (final ReportRow r in entry.value) {
        totalSec += _rowDurationSec(r);
        if (r.endTime == null) hasRunning = true;
      }
      return _VehicleEngineSummary(
        vehicleName: entry.key,
        sessionCount: entry.value.length,
        totalSeconds: totalSec,
        hasRunning: hasRunning,
      );
    }).toList();

    summaries.sort((a, b) => b.totalSeconds.compareTo(a.totalSeconds));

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

  String _formatDurationHms(int totalSeconds) {
    if (totalSeconds <= 0) return '00:00:00';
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
            'No engine on/off records found matching your criteria.',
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _summaries.length,
          itemBuilder: (BuildContext context, int index) {
            final _VehicleEngineSummary item = _summaries[index];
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
                          Icons.power_settings_new_rounded,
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
                            Row(
                              children: <Widget>[
                                Text(
                                  '${item.sessionCount} ${item.sessionCount == 1 ? 'session' : 'sessions'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                if (item.hasRunning) ...<Widget>[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD1FAE5),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Running',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                  ),
                                ],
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
                              _formatDurationHms(item.totalSeconds),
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
    int totalSec = 0;
    for (final ReportRow r in vehicleRows) {
      totalSec += _rowDurationSec(r);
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
              color: const Color(0xFFFFFBEB),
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
                    '${_formatDurationHms(totalSec)} • ${vehicleRows.length}',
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
            final int durSec = _rowDurationSec(r);
            final bool isRunning = r.endTime == null;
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
                        Row(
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
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isRunning
                                    ? const Color(0xFFD1FAE5)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isRunning ? 'Still Running' : 'ON → OFF',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: isRunning
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _badgeBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _badgeBorder),
                          ),
                          child: Text(
                            _formatDurationHms(durSec),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: _accentColor,
                            ),
                          ),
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
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'ENGINE ON',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatDateTime(r.startTime ?? r.timestamp),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'ENGINE OFF',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isRunning
                                      ? 'Still Running...'
                                      : _formatDateTime(r.endTime),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isRunning
                                        ? const Color(0xFF059669)
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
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
                                : _CachedEngineAddressText(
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
}

class _VehicleEngineSummary {
  const _VehicleEngineSummary({
    required this.vehicleName,
    required this.sessionCount,
    required this.totalSeconds,
    required this.hasRunning,
  });

  final String vehicleName;
  final int sessionCount;
  final int totalSeconds;
  final bool hasRunning;
}

class _CachedEngineAddressText extends StatefulWidget {
  const _CachedEngineAddressText({required this.lat, required this.lng});

  final double lat;
  final double lng;

  @override
  State<_CachedEngineAddressText> createState() =>
      _CachedEngineAddressTextState();
}

class _CachedEngineAddressTextState extends State<_CachedEngineAddressText> {
  static final Map<String, Future<String>> _cache = <String, Future<String>>{};
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = _getOrFetch();
  }

  @override
  void didUpdateWidget(covariant _CachedEngineAddressText oldWidget) {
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
