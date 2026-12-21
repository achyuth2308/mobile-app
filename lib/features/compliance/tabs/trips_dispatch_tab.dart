import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../data/models/vehicle.dart';
import '../../../data/repositories/compliance_repository.dart';
import '../widgets/compliance_shared.dart';

/// Module 2: Dispatch Plan, Trips Register (with POD & Milestones), and Trip Expenses.
class TripsDispatchTab extends StatefulWidget {
  const TripsDispatchTab({
    required this.repo,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.lists,
    required this.tripDash,
    required this.trips,
    required this.bookings,
    required this.tripExpenses,
    required this.onRefresh,
    super.key,
  });

  final ComplianceRepository repo;
  final List<Vehicle> vehicles;
  final String selectedVehicleId;
  final Map<String, dynamic> lists;
  final Map<String, dynamic> tripDash;
  final List<Map<String, dynamic>> trips;
  final List<Map<String, dynamic>> bookings;
  final List<Map<String, dynamic>> tripExpenses;
  final Future<void> Function() onRefresh;

  @override
  State<TripsDispatchTab> createState() => _TripsDispatchTabState();
}

class _TripsDispatchTabState extends State<TripsDispatchTab> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        buildSubChipRow(
          labels: const <String>[
            'Trip Dashboard',
            'Dispatch Plan',
            'Trips Register',
            'Trip Expenses',
          ],
          selectedIndex: _subTab,
          onSelected: (int i) => setState(() => _subTab = i),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: switch (_subTab) {
              0 => _buildTripDashboard(),
              1 => _buildDispatch(),
              2 => _buildTrips(),
              _ => _buildTripExpenses(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTripDashboard() {
    final Map<String, dynamic> dash = widget.tripDash;
    final Map<String, dynamic> kpis =
        (dash['kpis'] as Map?)?.cast<String, dynamic>() ?? dash;
    final List<dynamic> insights = (dash['insights'] as List?) ?? <dynamic>[];
    final List<dynamic> weeklySeries =
        (dash['weeklySeries'] as List?) ?? <dynamic>[];
    final List<dynamic> byVehicle =
        (dash['byVehicle'] as List?) ?? <dynamic>[];
    final List<dynamic> activeVehicles = byVehicle
        .where((dynamic v) =>
            (num.tryParse('${(v as Map)['trip_count'] ?? 0}') ?? 0) > 0)
        .toList();
    final List<dynamic> freightBreakdown =
        (dash['freightBreakdown'] as List?) ?? <dynamic>[];
    final List<dynamic> podPending =
        (dash['podPending'] as List?) ?? <dynamic>[];
    final List<dynamic> calendarWeeks =
        (dash['calendarWeeks'] as List?) ?? <dynamic>[];

    double maxWeekly = 1;
    for (final dynamic w in weeklySeries) {
      final Map<dynamic, dynamic> m = w as Map<dynamic, dynamic>;
      final double f = (num.tryParse('${m['freight'] ?? 0}') ?? 0).toDouble();
      final double p = (num.tryParse('${m['profit'] ?? 0}') ?? 0).toDouble();
      if (f > maxWeekly) maxWeekly = f;
      if (p > maxWeekly) maxWeekly = p;
    }

    double maxVehProfit = 1;
    for (final dynamic v in activeVehicles) {
      final double p =
          (num.tryParse('${(v as Map)['trip_profit'] ?? 0}') ?? 0).toDouble();
      if (p > maxVehProfit) maxVehProfit = p;
    }

    const List<Color> pieColors = <Color>[
      Color(0xFF2563EB),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF06B6D4),
      Color(0xFF8B5CF6),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.1,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard('Trips (30d)', '${kpis['trips_30d'] ?? 0}',
                Colors.blue.shade700),
            buildKpiCard('Freight (30d)', fmtInr(kpis['freight_30d']),
                Colors.green.shade700),
            buildKpiCard(
              'Trip Profit (30d · ${kpis['profit_pct_30d'] ?? 0}%)',
              fmtInr(kpis['profit_30d']),
              Colors.teal.shade700,
            ),
            buildKpiCard('Profit / km (30d)',
                '₹${kpis['profit_per_km_30d'] ?? 0}', Colors.indigo.shade700),
            buildKpiCard('To Collect (All)', fmtInr(kpis['to_collect_all']),
                Colors.orange.shade800),
            buildKpiCard(
              'POD Pending / Chase',
              '${kpis['pod_pending_count'] ?? 0} / ${kpis['pod_chase_count'] ?? 0}',
              Colors.red.shade700,
            ),
          ],
        ),
        if (insights.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'KEY INSIGHTS',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF92400E)),
                ),
                const SizedBox(height: 4),
                ...insights.map((dynamic m) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $m',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF78350F))),
                    )),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Freight & Profit by Week (6 weeks)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Freight & Profit by Week (6 weeks)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (weeklySeries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text('No weekly trip data yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 175,
                  child: BarChart(
                    BarChartData(
                      maxY: maxWeekly * 1.15,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: Color(0xFFE2E8F0),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 42,
                            getTitlesWidget: (double v, TitleMeta m) => Text(
                              v >= 100000
                                  ? '${(v / 100000).toStringAsFixed(1)}L'
                                  : v >= 1000
                                      ? '${(v / 1000).toStringAsFixed(0)}k'
                                      : '${v.toInt()}',
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF64748B)),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (double v, TitleMeta m) {
                              final int i = v.toInt();
                              if (i < 0 || i >= weeklySeries.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${(weeklySeries[i] as Map)['week'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 9.5, color: Color(0xFF475569)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List<BarChartGroupData>.generate(
                        weeklySeries.length,
                        (int i) {
                          final Map<dynamic, dynamic> row =
                              weeklySeries[i] as Map<dynamic, dynamic>;
                          final double f =
                              (num.tryParse('${row['freight'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double p =
                              (num.tryParse('${row['profit'] ?? 0}') ?? 0)
                                  .toDouble();
                          return BarChartGroupData(
                            x: i,
                            barsSpace: 4,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: f,
                                width: 10,
                                color: const Color(0xFF2563EB),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(3)),
                              ),
                              BarChartRodData(
                                toY: p < 0 ? 0 : p,
                                width: 10,
                                color: const Color(0xFF10B981),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(3)),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Wrap(
                  spacing: 14,
                  children: <Widget>[
                    _TripLegendDot(color: Color(0xFF2563EB), label: 'Freight'),
                    _TripLegendDot(color: Color(0xFF10B981), label: 'Profit'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Profit by Vehicle
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Profit by Vehicle',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (activeVehicles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No vehicle trips yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else
                SizedBox(
                  height: 170,
                  child: BarChart(
                    BarChartData(
                      maxY: maxVehProfit * 1.15,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: Color(0xFFE2E8F0),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 42,
                            getTitlesWidget: (double v, TitleMeta m) => Text(
                              v >= 100000
                                  ? '${(v / 100000).toStringAsFixed(1)}L'
                                  : v >= 1000
                                      ? '${(v / 1000).toStringAsFixed(0)}k'
                                      : '${v.toInt()}',
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF64748B)),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (double v, TitleMeta m) {
                              final int i = v.toInt();
                              if (i < 0 || i >= activeVehicles.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${(activeVehicles[i] as Map)['vehicle_number'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 9.5, color: Color(0xFF475569)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List<BarChartGroupData>.generate(
                        activeVehicles.length,
                        (int i) {
                          final double p = (num.tryParse(
                                      '${(activeVehicles[i] as Map)['trip_profit'] ?? 0}') ??
                                  0)
                              .toDouble();
                          return BarChartGroupData(
                            x: i,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: p < 0 ? 0 : p,
                                width: 24,
                                color: const Color(0xFF10B981),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Where the Freight Goes (Pie + Table)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Where the Freight Goes (30d)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (freightBreakdown.every((dynamic x) =>
                  (num.tryParse('${(x as Map)['amount'] ?? 0}') ?? 0) <= 0))
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text('No freight breakdown yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 170,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 28,
                      sectionsSpace: 2,
                      sections: List<PieChartSectionData>.generate(
                        freightBreakdown.length,
                        (int idx) {
                          final Map<dynamic, dynamic> item =
                              freightBreakdown[idx] as Map<dynamic, dynamic>;
                          final double amt =
                              (num.tryParse('${item['amount'] ?? 0}') ?? 0)
                                  .toDouble();
                          if (amt <= 0) {
                            return PieChartSectionData(
                                value: 0.0001, showTitle: false, radius: 0);
                          }
                          return PieChartSectionData(
                            value: amt,
                            color: pieColors[idx % pieColors.length],
                            radius: 52,
                            title: '${item['pct'] ?? 0}%',
                            titleStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ...List<Widget>.generate(freightBreakdown.length, (int idx) {
                  final Map<dynamic, dynamic> item =
                      freightBreakdown[idx] as Map<dynamic, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: pieColors[idx % pieColors.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${item['name'] ?? ''}',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                        Text(fmtInr(item['amount']),
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 42,
                          child: Text('${item['pct'] ?? 0}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFF64748B))),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Trip Profitability by Vehicle',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (byVehicle.isEmpty)
          buildEmptyCard(Icons.local_shipping_outlined, 'No vehicle trips yet',
              'Log trips to see vehicle-wise profitability.')
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 14,
                headingRowHeight: 38,
                dataRowMinHeight: 38,
                dataRowMaxHeight: 44,
                columns: const <DataColumn>[
                  DataColumn(label: Text('Vehicle')),
                  DataColumn(label: Text('Trips'), numeric: true),
                  DataColumn(label: Text('Km'), numeric: true),
                  DataColumn(label: Text('Freight'), numeric: true),
                  DataColumn(label: Text('Expenses'), numeric: true),
                  DataColumn(label: Text('Profit'), numeric: true),
                  DataColumn(label: Text('Profit/km'), numeric: true),
                  DataColumn(label: Text('Status')),
                ],
                rows: byVehicle.map((dynamic v) {
                  final Map<dynamic, dynamic> row = v as Map<dynamic, dynamic>;
                  final num profit =
                      num.tryParse('${row['trip_profit'] ?? 0}') ?? 0;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['vehicle_number'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text('${row['trip_count'] ?? 0}')),
                      DataCell(Text('${row['trip_km'] ?? 0}')),
                      DataCell(Text(fmtInr(row['trip_freight']))),
                      DataCell(Text(fmtInr(row['trip_expenses']))),
                      DataCell(Text(
                        fmtInr(profit),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: profit >= 0
                              ? const Color(0xFF047857)
                              : const Color(0xFFBE123C),
                        ),
                      )),
                      DataCell(Text(row['trip_profit_per_km'] != null
                          ? '₹${row['trip_profit_per_km']}'
                          : '—')),
                      DataCell(Text('${row['trip_status'] ?? '—'}',
                          style: const TextStyle(fontSize: 12))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const Text('POD Pending (Oldest First)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (podPending.isEmpty)
          buildEmptyCard(Icons.verified_outlined, 'All PODs received',
              'Pending POD trips will appear here.')
        else
          ...podPending.map((dynamic p) {
            final Map<dynamic, dynamic> t = p as Map<dynamic, dynamic>;
            final bool isChase = t['is_pod_chase'] == true;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                    '${t['trip_code'] ?? ''} · ${t['party_name'] ?? '—'}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${'${t['trip_date'] ?? ''}'.split('T').first} · ${t['vehicle_number'] ?? ''} · Collect ${fmtInr(t['to_collect'])}'),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isChase
                        ? const Color(0xFFFFE4E6)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${t['status_label'] ?? 'Pending'}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isChase
                          ? const Color(0xFFBE123C)
                          : const Color(0xFF92400E),
                    ),
                  ),
                ),
              ),
            );
          }),
        if (weeklySeries.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Trips by Week (6 weeks)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                headingRowHeight: 38,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 42,
                columns: const <DataColumn>[
                  DataColumn(label: Text('Week')),
                  DataColumn(label: Text('Trips'), numeric: true),
                  DataColumn(label: Text('Freight'), numeric: true),
                  DataColumn(label: Text('Profit'), numeric: true),
                ],
                rows: weeklySeries.map((dynamic w) {
                  final Map<dynamic, dynamic> row = w as Map<dynamic, dynamic>;
                  final num profit =
                      num.tryParse('${row['profit'] ?? 0}') ?? 0;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['week'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text('${row['trips'] ?? 0}')),
                      DataCell(Text(fmtInr(row['freight']))),
                      DataCell(Text(
                        fmtInr(profit),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: profit >= 0
                              ? const Color(0xFF047857)
                              : const Color(0xFFBE123C),
                        ),
                      )),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
        if (calendarWeeks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('6-Week Trip Calendar (Sun–Sat)',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                const Row(
                  children: <Widget>[
                    _CalHeader('Sun'),
                    _CalHeader('Mon'),
                    _CalHeader('Tue'),
                    _CalHeader('Wed'),
                    _CalHeader('Thu'),
                    _CalHeader('Fri'),
                    _CalHeader('Sat'),
                  ],
                ),
                const SizedBox(height: 4),
                ...calendarWeeks.map((dynamic wk) {
                  final List<dynamic> days =
                      ((wk as Map)['days'] as List?) ?? <dynamic>[];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: days.map((dynamic d) {
                        final Map<dynamic, dynamic> day =
                            d as Map<dynamic, dynamic>;
                        final bool isToday = day['isToday'] == true;
                        final int count =
                            int.tryParse('${day['count'] ?? 0}') ?? 0;
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: isToday
                                  ? const Color(0xFFEFF6FF)
                                  : count > 0
                                      ? const Color(0xFFECFDF5)
                                      : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isToday
                                    ? const Color(0xFF2563EB)
                                    : count > 0
                                        ? const Color(0xFFA7F3D0)
                                        : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              children: <Widget>[
                                Text(
                                  '${day['dayNum'] ?? ''}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isToday || count > 0
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isToday || count > 0
                                        ? const Color(0xFF0F172A)
                                        : const Color(0xFF94A3B8),
                                  ),
                                ),
                                Text(
                                  count > 0 ? '${count}t' : '·',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: count > 0
                                        ? const Color(0xFF047857)
                                        : const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTrips() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Trips (${widget.trips.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: widget.trips.isEmpty
                      ? null
                      : () => exportCsvAndShare(
                            context: context,
                            filename: 'trips-register.csv',
                            headers: const <String>[
                              'Trip ID',
                              'Date',
                              'Vehicle',
                              'Driver',
                              'From',
                              'To',
                              'Party',
                              'Km',
                              'Freight',
                              'Profit',
                              'POD',
                              'Status',
                            ],
                            rows: widget.trips
                                .map((Map<String, dynamic> r) => <dynamic>[
                                      r['trip_code'] ?? '#${r['id']}',
                                      '${r['trip_date'] ?? ''}'.split('T').first,
                                      r['vehicle_number'] ?? '',
                                      r['driver_name'] ?? '',
                                      r['from_location'] ?? '',
                                      r['to_location'] ?? '',
                                      r['party_name'] ?? '',
                                      r['distance_km'] ?? 0,
                                      r['freight_amount'] ?? 0,
                                      r['profit'] ?? 0,
                                      r['pod_status'] ?? '',
                                      r['delivery_status'] ?? '',
                                    ])
                                .toList(),
                          ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('CSV'),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  onPressed: _showAddTripSheet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Log Trip'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.trips.isEmpty)
          buildEmptyCard(Icons.local_shipping_outlined, 'No trips logged yet',
              'Log a trip or convert a Dispatch Booking into a Trip / LR.')
        else
          ...widget.trips.take(30).map((Map<String, dynamic> t) {
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          '${t['trip_code'] ?? '#${t['id']}'} · ${t['vehicle_number'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Chip(
                          label: Text('${t['delivery_status'] ?? 'Booked'}',
                              style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    Text(
                      '${t['from_location'] ?? '—'} → ${t['to_location'] ?? '—'}  ·  ${t['party_name'] ?? '—'}',
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Freight ${fmtInr(t['freight_amount'])} · Profit ${fmtInr(t['profit'])} · POD: ${t['pod_status']}',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () => launchWhatsApp(
                            context,
                            null,
                            'LR / Trip ${t['trip_code'] ?? '#${t['id']}'}\nVehicle: ${t['vehicle_number'] ?? '—'}\nRoute: ${t['from_location'] ?? '—'} → ${t['to_location'] ?? '—'}\nParty: ${t['party_name'] ?? '—'}\nFreight: ${fmtInr(t['freight_amount'])}\nStatus: ${t['delivery_status'] ?? 'Booked'}',
                          ),
                          icon: const Icon(Icons.share_rounded,
                              size: 16, color: Colors.green),
                          label: const Text('WhatsApp'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _showMilestonesSheet(t),
                          icon: const Icon(Icons.timeline_rounded, size: 16),
                          label: const Text('Milestones'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final String nextPod =
                                t['pod_status'] == 'Received'
                                    ? 'Pending'
                                    : 'Received';
                            await widget.repo.updateTrip(
                                t['id'], <String, dynamic>{'pod_status': nextPod});
                            await widget.onRefresh();
                          },
                          child: Text(t['pod_status'] == 'Received'
                              ? 'POD Received ✓'
                              : 'Mark POD'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDispatch() {
    final String today = DateTime.now().toIso8601String().substring(0, 10);
    final int queueCount = widget.bookings
        .where((Map<String, dynamic> b) =>
            b['trip_id'] == null &&
            b['stage'] != 'Cancelled' &&
            b['stage'] != 'Completed')
        .length;
    final int todayCount = widget.bookings
        .where((Map<String, dynamic> b) =>
            '${b['dispatch_date'] ?? ''}'.startsWith(today))
        .length;
    final int needsVehCount = widget.bookings
        .where((Map<String, dynamic> b) =>
            b['vehicle_id'] == null && b['stage'] != 'Cancelled')
        .length;
    final int convertedCount = widget.bookings
        .where((Map<String, dynamic> b) => b['trip_id'] != null)
        .length;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard(
                'To Dispatch (Queue)', '$queueCount', Colors.blueGrey.shade800),
            buildKpiCard(
                "Today's Dispatches", '$todayCount', Colors.blue.shade700),
            buildKpiCard(
                'Needs Vehicle', '$needsVehCount', Colors.orange.shade700),
            buildKpiCard(
                'Converted to LR', '$convertedCount', Colors.green.shade700),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Dispatch Plan (${widget.bookings.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddBookingSheet,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Booking'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.bookings.isEmpty)
          buildEmptyCard(Icons.event_note_outlined, 'No dispatch bookings',
              'Plan upcoming loads here and convert to Trip / LR in 1 tap.')
        else
          ...widget.bookings.take(25).map(
                (Map<String, dynamic> b) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${b['booking_code']} · ${b['party_name']}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${b['from_location'] ?? '—'} → ${b['to_location'] ?? '—'} · ${b['stage']}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          icon: const Icon(Icons.share_rounded,
                              color: Colors.green),
                          onPressed: () => launchWhatsApp(
                            context,
                            null,
                            'Dispatch ${b['booking_code']}\nRoute: ${b['from_location'] ?? '—'} → ${b['to_location'] ?? '—'}\nParty: ${b['party_name'] ?? '—'}\nStage: ${b['stage']}',
                          ),
                        ),
                        if (b['trip_id'] == null && b['stage'] != 'Cancelled')
                          TextButton(
                            onPressed: () async {
                              await widget.repo.convertBookingToTrip(b['id']);
                              await widget.onRefresh();
                            },
                            child: const Text('Convert'),
                          )
                        else
                          Text('LR #${b['trip_id'] ?? ''}'),
                      ],
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildTripExpenses() {
    final DateTime cutoff = DateTime.now().subtract(const Duration(days: 30));
    int entries30d = 0;
    double amt30d = 0;
    double repairsAll = 0;
    double puncturesAll = 0;
    double advanceAll = 0;
    double totalAll = 0;
    for (final Map<String, dynamic> e in widget.tripExpenses) {
      final double amt = (num.tryParse('${e['amount'] ?? 0}') ?? 0).toDouble();
      final String head = '${e['expense_head'] ?? ''}'.toLowerCase();
      final DateTime? dt = DateTime.tryParse('${e['expense_date'] ?? ''}');
      totalAll += amt;
      if (dt != null && !dt.isBefore(cutoff)) {
        entries30d++;
        amt30d += amt;
      }
      if (head.contains('repair')) repairsAll += amt;
      if (head.contains('puncture')) puncturesAll += amt;
      if (head.contains('advance')) advanceAll += amt;
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard(
                'Entries (30d)', '$entries30d', Colors.blueGrey.shade800),
            buildKpiCard('Amount (30d)', fmtInr(amt30d), Colors.blue.shade700),
            buildKpiCard(
                'Road Repairs (all)', fmtInr(repairsAll), Colors.orange.shade700),
            buildKpiCard(
                'Punctures (all)', fmtInr(puncturesAll), Colors.amber.shade800),
            buildKpiCard(
                'Driver Advance (all)', fmtInr(advanceAll), Colors.teal.shade700),
            buildKpiCard('All Time (${widget.tripExpenses.length})',
                fmtInr(totalAll), Colors.indigo.shade700),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Trip Expenses (${widget.tripExpenses.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: () {
                if (widget.trips.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please log a Trip first in Trips Register.'),
                    ),
                  );
                  return;
                }
                _showAddTripExpenseSheet();
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Expense'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.tripExpenses.isEmpty)
          buildEmptyCard(Icons.receipt_outlined, 'No extra trip expenses',
              'Log on-road repairs, weighbridge, or extra loading charges.')
        else
          ...widget.tripExpenses.take(30).map((Map<String, dynamic> te) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${te['trip_code'] ?? ''} · ${te['head']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${te['paid_by'] ?? 'Cash'}'),
                  trailing: Text(fmtInr(te['amount']),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              )),
      ],
    );
  }

  String _defaultVid() {
    if (widget.selectedVehicleId.isNotEmpty &&
        widget.vehicles.any((Vehicle v) => v.id == widget.selectedVehicleId)) {
      return widget.selectedVehicleId;
    }
    return widget.vehicles.isNotEmpty ? widget.vehicles.first.id : '';
  }

  Future<void> _showAddTripSheet() async {
    String vid = _defaultVid();
    String payType = 'To be billed';
    final TextEditingController driverCtrl = TextEditingController();
    final TextEditingController partyCtrl = TextEditingController();
    final TextEditingController fromCtrl = TextEditingController();
    final TextEditingController toCtrl = TextEditingController();
    final TextEditingController kmCtrl = TextEditingController();
    final TextEditingController freightCtrl = TextEditingController();
    final TextEditingController advCtrl = TextEditingController();
    final TextEditingController tollCtrl = TextEditingController();
    final TextEditingController bhattaCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Log Trip / LR',
          fields: <Widget>[
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: vid,
              decoration: sheetDec('Vehicle *'),
              items: widget.vehicles
                  .map((Vehicle v) => DropdownMenuItem<String>(
                      value: v.id, child: Text(vehicleLabel(v))))
                  .toList(),
              onChanged: (String? v) => setModal(() => vid = v ?? ''),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: driverCtrl,
                      decoration: sheetDec('Driver Name')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: partyCtrl,
                      decoration: sheetDec('Party Name')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: fromCtrl,
                      decoration: sheetDec('From Location')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: toCtrl, decoration: sheetDec('To Location')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: kmCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Distance (km)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
              isExpanded: true,
                    value: payType,
                    decoration: sheetDec('Payment Type'),
                    items: const <String>['To be billed', 'To pay', 'Paid']
                        .map((String p) =>
                            DropdownMenuItem<String>(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (String? v) =>
                        setModal(() => payType = v ?? payType),
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: freightCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Freight (₹)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: advCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Advance (₹)')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: tollCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Toll (₹)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: bhattaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Bhatta (₹)')),
                ),
              ],
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addTrip(<String, dynamic>{
                'vehicle_id': vid,
                'trip_date': DateTime.now().toIso8601String().substring(0, 10),
                if (driverCtrl.text.trim().isNotEmpty)
                  'driver_name': driverCtrl.text.trim(),
                'party_name': partyCtrl.text.trim(),
                'from_location': fromCtrl.text.trim(),
                'to_location': toCtrl.text.trim(),
                'distance_km': num.tryParse(kmCtrl.text) ?? 0,
                'freight_amount': num.tryParse(freightCtrl.text) ?? 0,
                'advance_amount': num.tryParse(advCtrl.text) ?? 0,
                'toll_amount': num.tryParse(tollCtrl.text) ?? 0,
                'bhatta_other_amount': num.tryParse(bhattaCtrl.text) ?? 0,
                'payment_type': payType,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Trip'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddBookingSheet() async {
    String vid = _defaultVid();
    final TextEditingController partyCtrl = TextEditingController();
    final TextEditingController fromCtrl = TextEditingController();
    final TextEditingController toCtrl = TextEditingController();
    final TextEditingController matCtrl = TextEditingController();
    final TextEditingController wtCtrl = TextEditingController();
    final TextEditingController freightCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'New Dispatch Booking',
        fields: <Widget>[
          DropdownButtonFormField<String>(
              isExpanded: true,
            value: vid,
            decoration: sheetDec('Vehicle (optional)'),
            items: widget.vehicles
                .map((Vehicle v) => DropdownMenuItem<String>(
                    value: v.id, child: Text(vehicleLabel(v))))
                .toList(),
            onChanged: (String? v) => vid = v ?? '',
          ),
          TextField(
              controller: partyCtrl,
              decoration: sheetDec('Party Name *')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: fromCtrl,
                    decoration: sheetDec('From Location')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: toCtrl, decoration: sheetDec('To Location')),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: matCtrl, decoration: sheetDec('Material')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: wtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Weight (Tonnes)')),
              ),
            ],
          ),
          TextField(
              controller: freightCtrl,
              keyboardType: TextInputType.number,
              decoration: sheetDec('Est. Freight (₹)')),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            if (partyCtrl.text.trim().isEmpty) return;
            await widget.repo.addDispatchBooking(<String, dynamic>{
              'vehicle_id': vid.isEmpty ? null : vid,
              'dispatch_on': DateTime.now().toIso8601String().substring(0, 10),
              'party_name': partyCtrl.text.trim(),
              'from_location': fromCtrl.text.trim(),
              'to_location': toCtrl.text.trim(),
              if (matCtrl.text.trim().isNotEmpty)
                'material': matCtrl.text.trim(),
              if (wtCtrl.text.trim().isNotEmpty)
                'weight_tonnes': num.tryParse(wtCtrl.text) ?? 0,
              'estimated_freight': num.tryParse(freightCtrl.text) ?? 0,
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save Booking'),
        ),
      ),
    );
  }

  Future<void> _showAddTripExpenseSheet() async {
    dynamic tripId = widget.trips.first['id'];
    final List<String> heads = getListOptions(
      widget.lists,
      'trip_expense_heads',
      const <String>[
        'Repair on road',
        'Tyre puncture',
        'Parking',
        'Weighbridge',
        'Extra loading',
        'Extra diesel',
        'Other',
      ],
    );
    final List<String> modes = getListOptions(
      widget.lists,
      'paid_by_modes',
      const <String>['Cash', 'UPI', 'Driver advance'],
    );
    String head = heads.first;
    String paidBy = modes.first;
    final TextEditingController amtCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Add Trip Expense',
          fields: <Widget>[
            DropdownButtonFormField<dynamic>(
              isExpanded: true,
              value: tripId,
              decoration: sheetDec('Trip *'),
              items: widget.trips
                  .take(20)
                  .map((Map<String, dynamic> t) => DropdownMenuItem<dynamic>(
                        value: t['id'],
                        child: Text(
                            '${t['trip_code'] ?? '#${t['id']}'} (${t['vehicle_number'] ?? ''})'),
                      ))
                  .toList(),
              onChanged: (dynamic v) => setModal(() => tripId = v),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: head,
              decoration: sheetDec('Expense Head *'),
              items: heads
                  .map((String h) =>
                      DropdownMenuItem<String>(value: h, child: Text(h)))
                  .toList(),
              onChanged: (String? v) => setModal(() => head = v ?? head),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: amtCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Amount (₹) *')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: paidBy,
                    decoration: sheetDec('Paid By'),
                    items: modes
                        .map((String m) =>
                            DropdownMenuItem<String>(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (String? v) =>
                        setModal(() => paidBy = v ?? paidBy),
                  ),
                ),
              ],
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addTripExpense(<String, dynamic>{
                'trip_id': tripId,
                'expense_date':
                    DateTime.now().toIso8601String().substring(0, 10),
                'head': head,
                'amount': num.tryParse(amtCtrl.text) ?? 0,
                'paid_by': paidBy,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Expense'),
          ),
        ),
      ),
    );
  }

  Future<void> _showMilestonesSheet(Map<String, dynamic> trip) async {
    final List<Map<String, dynamic>> items =
        await widget.repo.listTripMilestones(trip['id']);
    if (!mounted) return;
    String status = 'In transit';
    final TextEditingController placeCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Delivery Milestones · ${trip['trip_code'] ?? ''}',
          fields: <Widget>[
            if (items.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: items
                      .map((Map<String, dynamic> m) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• ${fmtDate(m['milestone_date'])} — ${m['status']} (${m['place'] ?? ''})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ))
                      .toList(),
                ),
              ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: status,
              decoration: sheetDec('Update Status'),
              items: const <String>[
                'Loaded',
                'In transit',
                'Reached',
                'Unloaded',
                'Delivered',
              ]
                  .map((String s) =>
                      DropdownMenuItem<String>(value: s, child: Text(s)))
                  .toList(),
              onChanged: (String? v) => setModal(() => status = v ?? status),
            ),
            TextField(
                controller: placeCtrl, decoration: sheetDec('Current Place')),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addTripMilestone(
                trip['id'],
                <String, dynamic>{
                  'milestone_date':
                      DateTime.now().toIso8601String().substring(0, 10),
                  'status': status,
                  'place': placeCtrl.text.trim(),
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Add Milestone'),
          ),
        ),
      ),
    );
  }
}

class _TripLegendDot extends StatelessWidget {
  const _TripLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
      ],
    );
  }
}

class _CalHeader extends StatelessWidget {
  const _CalHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B)),
        ),
      ),
    );
  }
}
