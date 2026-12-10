import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/geocoder.dart';
import '../../../data/models/report_models.dart';

/// Card-based interactive report view for Distance reports.
/// Matches the 2-screen pattern of [EventCardReportView]:
/// - Screen 1: Vehicle summary cards (total distance, day count, date range)
/// - Screen 2: Daily distance cards for the selected vehicle.
class DistanceCardReportView extends StatefulWidget {
  const DistanceCardReportView({
    required this.rows,
    required this.startDate,
    required this.endDate,
    super.key,
  });

  final List<ReportRow> rows;
  final DateTime startDate;
  final DateTime endDate;

  @override
  State<DistanceCardReportView> createState() => _DistanceCardReportViewState();
}

class _DistanceCardReportViewState extends State<DistanceCardReportView> {
  String? _selectedVehicle;
  bool _showChart = true;
  late Map<String, List<ReportRow>> _groupedByVehicle;
  late List<_VehicleDistanceSummary> _summaries;
  double _totalFleetKm = 0;
  double _avgVehicleKm = 0;

  static const Color _accentColor = Color(0xFF059669);
  static const Color _barColor = Color(0xFF10B981);
  static const Color _badgeBg = Color(0xFFD1FAE5);
  static const Color _badgeBorder = Color(0xFFA7F3D0);

  @override
  void initState() {
    super.initState();
    _rebuildGroups();
  }

  @override
  void didUpdateWidget(covariant DistanceCardReportView oldWidget) {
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
      grouped.putIfAbsent(key.isEmpty ? 'Unknown Vehicle' : key, () => <ReportRow>[]).add(r);
    }

    final List<_VehicleDistanceSummary> summaries = grouped.entries.map((entry) {
      double totalKm = 0;
      String? plate;
      for (final ReportRow r in entry.value) {
        totalKm += r.distanceKm ?? 0;
        plate ??= r.plate;
      }
      return _VehicleDistanceSummary(
        vehicleName: entry.key,
        plate: plate,
        totalKm: totalKm,
        dayCount: entry.value.length,
      );
    }).toList();

    summaries.sort((a, b) => b.totalKm.compareTo(a.totalKm));

    double totalFleetKm = 0;
    for (final _VehicleDistanceSummary s in summaries) {
      totalFleetKm += s.totalKm;
    }

    _groupedByVehicle = grouped;
    _summaries = summaries;
    _totalFleetKm = totalFleetKm;
    _avgVehicleKm = summaries.isNotEmpty ? totalFleetKm / summaries.length : 0;
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd-MM-yyyy').format(dt);
  }

  String _formatShortDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM').format(dt);
  }

  String _formatDuration(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) return '—';
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')} h';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No distance records found matching your criteria.',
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

    final bool isSingleVehicle = _summaries.length == 1;
    final List<_ChartBarItem> chartItems = isSingleVehicle
        ? (_groupedByVehicle[_summaries.first.vehicleName] ?? const <ReportRow>[])
            .map(
              (r) => _ChartBarItem(
                label: r.date != null ? DateFormat('dd/MM').format(r.date!) : '—',
                value: r.distanceKm ?? 0,
              ),
            )
            .toList()
        : _summaries
            .take(10)
            .map((s) {
              final String shortName = (s.plate != null && s.plate!.isNotEmpty)
                  ? s.plate!
                  : (s.vehicleName.contains('_')
                      ? s.vehicleName.split('_').last
                      : s.vehicleName);
              return _ChartBarItem(label: shortName, value: s.totalKm);
            })
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildOverviewRow(isSingleVehicle: isSingleVehicle),
        if (chartItems.isNotEmpty)
          _buildChartCard(
            title: isSingleVehicle
                ? 'Daily Distance'
                : (_summaries.length > 10
                    ? 'Top 10 Vehicles by Distance'
                    : 'Distance by Vehicle'),
            items: chartItems,
          ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _summaries.length,
          itemBuilder: (BuildContext context, int index) {
        final _VehicleDistanceSummary item = _summaries[index];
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
                      Icons.route_rounded,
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
                        const SizedBox(height: 3),
                        Text(
                          item.plate != null && item.plate!.isNotEmpty
                              ? '${item.plate} • ${item.dayCount} ${item.dayCount == 1 ? 'day' : 'days'}'
                              : '${item.dayCount} ${item.dayCount == 1 ? 'day' : 'days'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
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
                          '${item.totalKm.toStringAsFixed(2)} km',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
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
    double vehicleTotalKm = 0;
    for (final ReportRow r in vehicleRows) {
      vehicleTotalKm += r.distanceKm ?? 0;
    }

    final List<_ChartBarItem> dailyItems = vehicleRows
        .map(
          (r) => _ChartBarItem(
            label: r.date != null ? DateFormat('dd/MM').format(r.date!) : '—',
            value: r.distanceKm ?? 0,
          ),
        )
        .toList();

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
              color: const Color(0xFFECFDF5),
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
                      fontSize: 14,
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
                    '${vehicleTotalKm.toStringAsFixed(1)} km • ${vehicleRows.length}d',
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
        if (dailyItems.isNotEmpty)
          _buildChartCard(
            title: 'Daily Distance',
            items: dailyItems,
          ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: vehicleRows.length,
          itemBuilder: (BuildContext context, int index) {
            final ReportRow r = vehicleRows[index];
            final double km = r.distanceKm ?? 0;
            final double? startOdo = r.startOdometer;
            final double? endOdo = r.endOdometer;
            final int? durSec = r.durationSecVal ?? r.durationSeconds;

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _formatDate(r.date),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: Color(0xFF0F172A),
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
                            '${km.toStringAsFixed(2)} km',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: _accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (startOdo != null || endOdo != null || (durSec != null && durSec > 0)) ...<Widget>[
                      const SizedBox(height: 8),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: <Widget>[
                          if (startOdo != null)
                            _buildMetaItem(
                              'Start Odo',
                              '${startOdo.toStringAsFixed(1)} km',
                            ),
                          if (endOdo != null)
                            _buildMetaItem(
                              'End Odo',
                              '${endOdo.toStringAsFixed(1)} km',
                            ),
                          if (durSec != null && durSec > 0)
                            _buildMetaItem(
                              'Duration',
                              _formatDuration(durSec),
                            ),
                        ],
                      ),
                    ],
                    if ((r.fromLocation != null &&
                            r.fromLocation!.trim().isNotEmpty) ||
                        (r.startLat != null && r.startLng != null) ||
                        (r.toLocation != null &&
                            r.toLocation!.trim().isNotEmpty) ||
                        (r.endLat != null && r.endLng != null)) ...<Widget>[
                      const SizedBox(height: 8),
                      if (r.fromLocation != null &&
                          r.fromLocation!.trim().isNotEmpty)
                        _buildLocationRow(
                          Icons.trip_origin_rounded,
                          const Color(0xFF059669),
                          'Start',
                          r.fromLocation!.trim(),
                        )
                      else if (r.startLat != null && r.startLng != null)
                        _buildAsyncLocationRow(
                          Icons.trip_origin_rounded,
                          const Color(0xFF059669),
                          'Start',
                          r.startLat!,
                          r.startLng!,
                        ),
                      if (r.toLocation != null &&
                          r.toLocation!.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        _buildLocationRow(
                          Icons.location_on_rounded,
                          const Color(0xFFDC2626),
                          'End',
                          r.toLocation!.trim(),
                        ),
                      ] else if (r.endLat != null && r.endLng != null) ...<Widget>[
                        const SizedBox(height: 4),
                        _buildAsyncLocationRow(
                          Icons.location_on_rounded,
                          const Color(0xFFDC2626),
                          'End',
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
      ],
    );
  }

  Widget _buildChartCard({
    required String title,
    required List<_ChartBarItem> items,
  }) {
    double maxVal = 0;
    for (final _ChartBarItem item in items) {
      if (item.value > maxVal) maxVal = item.value;
    }
    if (maxVal <= 0) maxVal = 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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
            InkWell(
              onTap: () => setState(() => _showChart = !_showChart),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.bar_chart_rounded,
                        size: 18,
                        color: _accentColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  Icon(
                    _showChart
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: const Color(0xFF64748B),
                  ),
                ],
              ),
            ),
            if (_showChart) ...<Widget>[
              const SizedBox(height: 16),
              SizedBox(
                height: 190,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: maxVal * 1.15,
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final _ChartBarItem item = items[group.x];
                          return BarTooltipItem(
                            '${item.label}\n${item.value.toStringAsFixed(1)} km',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          getTitlesWidget: (double value, TitleMeta meta) {
                            if (value == meta.max && value % 10 != 0) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              value.toInt().toString(),
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF64748B),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (double value, TitleMeta meta) {
                            final int idx = value.toInt();
                            if (idx < 0 || idx >= items.length) {
                              return const SizedBox.shrink();
                            }
                            final String lbl = items[idx].label;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                lbl.length > 7 ? '${lbl.substring(0, 6)}…' : lbl,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF475569),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (double value) => const FlLine(
                        color: Color(0xFFF1F5F9),
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: List<BarChartGroupData>.generate(
                      items.length,
                      (int i) => BarChartGroupData(
                        x: i,
                        barRods: <BarChartRodData>[
                          BarChartRodData(
                            toY: items[i].value,
                            color: _barColor,
                            width: items.length > 10 ? 10 : 16,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxVal * 1.15,
                              color: const Color(0xFFF1F5F9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewRow({required bool isSingleVehicle}) {
    final int totalDays = widget.rows.length;
    final double avgPerDay = totalDays > 0 ? _totalFleetKm / totalDays : 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _buildStatCard(
              label: 'Total Distance',
              value: '${_totalFleetKm.toStringAsFixed(1)} km',
              icon: Icons.route_rounded,
              bgColor: const Color(0xFFECFDF5),
              borderColor: const Color(0xFFA7F3D0),
              iconBg: const Color(0xFFD1FAE5),
              accentColor: const Color(0xFF059669),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStatCard(
              label: isSingleVehicle ? 'Avg / Day' : 'Avg / Vehicle',
              value: isSingleVehicle
                  ? '${avgPerDay.toStringAsFixed(1)} km'
                  : '${_avgVehicleKm.toStringAsFixed(1)} km',
              icon: Icons.analytics_outlined,
              bgColor: const Color(0xFFEEF2FF),
              borderColor: const Color(0xFFC7D2FE),
              iconBg: const Color(0xFFE0E7FF),
              accentColor: const Color(0xFF4F46E5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required Color iconBg,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
          child: _CoordinateAddressText(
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
              fontSize: 11,
              color: Color(0xFF475569),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildMetaItem(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
      ],
    );
  }
}

class _VehicleDistanceSummary {
  const _VehicleDistanceSummary({
    required this.vehicleName,
    required this.plate,
    required this.totalKm,
    required this.dayCount,
  });

  final String vehicleName;
  final String? plate;
  final double totalKm;
  final int dayCount;
}

class _ChartBarItem {
  const _ChartBarItem({required this.label, required this.value});

  final String label;
  final double value;
}

class _CoordinateAddressText extends StatefulWidget {
  const _CoordinateAddressText({
    required this.label,
    required this.lat,
    required this.lng,
  });

  final String label;
  final double lat;
  final double lng;

  @override
  State<_CoordinateAddressText> createState() => _CoordinateAddressTextState();
}

class _CoordinateAddressTextState extends State<_CoordinateAddressText> {
  static final Map<String, Future<String>> _cache = <String, Future<String>>{};
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = _getOrFetch();
  }

  @override
  void didUpdateWidget(covariant _CoordinateAddressText oldWidget) {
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
            fontSize: 11,
            color: Color(0xFF475569),
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}
