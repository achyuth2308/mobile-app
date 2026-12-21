import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../data/models/vehicle.dart';
import '../../../data/repositories/compliance_repository.dart';
import '../widgets/compliance_shared.dart';

/// Module 1: Profit & Heatmap, Fixed Costs, Diesel & Service, Tyres & Papers, Other & Settings.
class ExpenseMaintenanceTab extends StatefulWidget {
  const ExpenseMaintenanceTab({
    required this.repo,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.monthsWindow,
    required this.onMonthsChange,
    required this.fleetDash,
    required this.vehiclesSummary,
    required this.analytics,
    required this.fixedCosts,
    required this.dieselLogs,
    required this.serviceJobs,
    required this.tyres,
    required this.documents,
    required this.expenditures,
    required this.revenues,
    required this.settings,
    required this.lists,
    required this.pnlRows,
    required this.onRefresh,
    super.key,
  });

  final ComplianceRepository repo;
  final List<Vehicle> vehicles;
  final String selectedVehicleId;
  final int monthsWindow;
  final ValueChanged<int> onMonthsChange;
  final Map<String, dynamic> fleetDash;
  final List<Map<String, dynamic>> vehiclesSummary;
  final Map<String, dynamic> analytics;
  final List<Map<String, dynamic>> fixedCosts;
  final List<Map<String, dynamic>> dieselLogs;
  final List<Map<String, dynamic>> serviceJobs;
  final List<Map<String, dynamic>> tyres;
  final List<Map<String, dynamic>> documents;
  final List<Map<String, dynamic>> expenditures;
  final List<Map<String, dynamic>> revenues;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> lists;
  final List<Map<String, dynamic>> pnlRows;
  final Future<void> Function() onRefresh;

  @override
  State<ExpenseMaintenanceTab> createState() => _ExpenseMaintenanceTabState();
}

class _ExpenseMaintenanceTabState extends State<ExpenseMaintenanceTab> {
  int _subTab = 0;
  int _pnlMode = 0; // 0: Profit & Heatmap, 1: Fixed Costs, 2: Date-Range P&L

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        buildSubChipRow(
          labels: const <String>[
            'Fleet Cost Dashboard',
            'Vehicles',
            'Diesel Log',
            'Service & Repairs',
            'Tyres',
            'Documents',
            'Other Expenses',
            'Revenues',
            'Profit & Loss',
            'Lists & Settings',
          ],
          selectedIndex: _subTab,
          onSelected: (int i) => setState(() => _subTab = i),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: switch (_subTab) {
              0 => _buildCostDashboard(),
              1 => _buildVehiclesMaster(),
              2 => _buildDieselOnly(),
              3 => _buildServiceOnly(),
              4 => _buildTyresOnly(),
              5 => _buildDocumentsOnly(),
              6 => _buildExpendituresOnly(),
              7 => _buildRevenuesOnly(),
              8 => _buildProfitAndLossHub(),
              _ => _buildListsAndSettings(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCostDashboard() {
    final Map<String, dynamic> kpis =
        (widget.fleetDash['kpis'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final List<dynamic> monthlySeries =
        (widget.fleetDash['monthlySeries'] as List?) ?? <dynamic>[];
    final List<dynamic> repairsByWork =
        (widget.fleetDash['repairsByWork'] as List?) ?? <dynamic>[];
    final List<dynamic> byVehicle =
        (widget.fleetDash['byVehicle'] as List?) ?? <dynamic>[];
    final List<dynamic> renewals =
        (widget.fleetDash['nextRenewals'] as List?) ?? <dynamic>[];
    final List<dynamic> papersBoard =
        (widget.fleetDash['papersBoard'] as List?) ?? <dynamic>[];
    final List<String> paperTypes = getListOptions(
      widget.lists,
      'paper_types',
      const <String>[
        'Insurance',
        'National Permit',
        'State Permit',
        'Fitness',
        'PUC',
        'Road Tax',
        'Goods Authorisation',
      ],
    );

    double maxMonthlyTotal = 1;
    for (final dynamic m in monthlySeries) {
      final num total = num.tryParse('${(m as Map)['total'] ?? 0}') ?? 0;
      if (total.toDouble() > maxMonthlyTotal) {
        maxMonthlyTotal = total.toDouble();
      }
    }

    double maxWorkCost = 1;
    for (final dynamic w in repairsByWork) {
      final num cost = num.tryParse('${(w as Map)['total_cost'] ?? 0}') ?? 0;
      if (cost.toDouble() > maxWorkCost) {
        maxWorkCost = cost.toDouble();
      }
    }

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
            buildKpiCard(
              'Diesel (30d · ${kpis['litres_30d'] ?? 0} L)',
              fmtInr(kpis['diesel_30d']),
              Colors.blue.shade700,
            ),
            buildKpiCard(
              'Service & Repairs (30d)',
              fmtInr(kpis['repairs_30d']),
              Colors.orange.shade700,
            ),
            buildKpiCard(
              'Fleet Mileage (30d)',
              (num.tryParse('${kpis['fleet_mileage_30d'] ?? 0}') ?? 0) > 0
                  ? '${kpis['fleet_mileage_30d']} km/L'
                  : '—',
              Colors.teal.shade700,
            ),
            buildKpiCard(
              'Tyres (All logged)',
              fmtInr(kpis['tyres_all']),
              Colors.purple.shade700,
            ),
            buildKpiCard(
              'Service Due',
              '${kpis['service_due_count'] ?? 0}',
              Colors.red.shade700,
            ),
            buildKpiCard(
              'Papers Due',
              '${kpis['papers_due_count'] ?? 0}',
              Colors.amber.shade800,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Last 6 Months Spend (Diesel, Repairs & Tyres)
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
              const Text(
                'Last 6 Months Spend (Diesel, Repairs & Tyres)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              if (monthlySeries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text('No spend data yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 185,
                  child: BarChart(
                    BarChartData(
                      maxY: maxMonthlyTotal * 1.15,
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
                              if (i < 0 || i >= monthlySeries.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${(monthlySeries[i] as Map)['label'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 10, color: Color(0xFF475569)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List<BarChartGroupData>.generate(
                        monthlySeries.length,
                        (int i) {
                          final Map<dynamic, dynamic> row =
                              monthlySeries[i] as Map<dynamic, dynamic>;
                          final double diesel =
                              (num.tryParse('${row['diesel'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double repairs =
                              (num.tryParse('${row['repairs'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double tyres =
                              (num.tryParse('${row['tyres'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double total = diesel + repairs + tyres;
                          return BarChartGroupData(
                            x: i,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: total,
                                width: 22,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                                rodStackItems: <BarChartRodStackItem>[
                                  BarChartRodStackItem(
                                      0, diesel, const Color(0xFF2563EB)),
                                  BarChartRodStackItem(diesel, diesel + repairs,
                                      const Color(0xFFF59E0B)),
                                  BarChartRodStackItem(diesel + repairs, total,
                                      const Color(0xFF10B981)),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: <Widget>[
                    _ChartLegendDot(color: Color(0xFF2563EB), label: 'Diesel'),
                    _ChartLegendDot(
                        color: Color(0xFFF59E0B), label: 'Service & Repairs'),
                    _ChartLegendDot(color: Color(0xFF10B981), label: 'Tyres'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Repairs by Work Type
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
              const Text(
                'Repairs by Work Type',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              if (repairsByWork.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text('No service jobs logged yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else
                ...repairsByWork.map((dynamic w) {
                  final Map<dynamic, dynamic> item =
                      w as Map<dynamic, dynamic>;
                  final double cost =
                      (num.tryParse('${item['total_cost'] ?? 0}') ?? 0)
                          .toDouble();
                  final double ratio =
                      (cost / maxWorkCost).clamp(0.0, 1.0).toDouble();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${item['work_type'] ?? 'Other'}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              fmtInr(cost),
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 10,
                            backgroundColor: const Color(0xFFF1F5F9),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFFF59E0B)),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Month by Month (6 Months)
        const Text('Month by Month (6 Months)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (monthlySeries.isEmpty)
          buildEmptyCard(Icons.calendar_month_outlined, 'No monthly data',
              'Log diesel, repairs, or tyres to see monthly totals.')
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
                columnSpacing: 16,
                headingRowHeight: 38,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 42,
                columns: const <DataColumn>[
                  DataColumn(label: Text('Month')),
                  DataColumn(label: Text('Diesel'), numeric: true),
                  DataColumn(label: Text('Repairs'), numeric: true),
                  DataColumn(label: Text('Tyres'), numeric: true),
                  DataColumn(label: Text('Total'), numeric: true),
                ],
                rows: monthlySeries.map((dynamic m) {
                  final Map<dynamic, dynamic> row =
                      m as Map<dynamic, dynamic>;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['label'] ?? '—'}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text(fmtInr(row['diesel']))),
                      DataCell(Text(fmtInr(row['repairs']))),
                      DataCell(Text(fmtInr(row['tyres']))),
                      DataCell(Text(fmtInr(row['total']),
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const Text('Next Renewals',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (renewals.isEmpty)
          buildEmptyCard(Icons.verified_outlined, 'No documents logged',
              'Add vehicle papers in Documents to track renewals.')
        else
          ...renewals.take(10).map((dynamic r) {
            final Map<String, dynamic> item =
                Map<String, dynamic>.from(r as Map);
            final int daysLeft =
                int.tryParse('${item['days_left'] ?? 0}') ?? 0;
            final String status = '${item['status'] ?? ''}';
            final Color badgeColor = status == 'expired'
                ? const Color(0xFFBE123C)
                : status == 'expiring_soon'
                    ? const Color(0xFFB45309)
                    : const Color(0xFF047857);
            final String badgeLabel = daysLeft < 0
                ? 'Renewal passed'
                : status == 'expiring_soon'
                    ? 'Renew in ${daysLeft}d'
                    : 'Valid';
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${item['vehicle_number']} · ${item['doc_type']}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Due: ${fmtDate(item['expiry_date'])} · ${daysLeft}d left'),
                trailing: Text(badgeLabel,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: badgeColor)),
              ),
            );
          }),
        const SizedBox(height: 14),
        const Text('Spend & Service Status by Vehicle',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (byVehicle.isEmpty)
          buildEmptyCard(Icons.local_shipping_outlined, 'No vehicle spend yet',
              'Vehicle-wise spend will appear here once entries are logged.')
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
                  DataColumn(label: Text('Vehicle No.')),
                  DataColumn(label: Text('Type')),
                  DataColumn(label: Text('Odometer'), numeric: true),
                  DataColumn(label: Text('Diesel'), numeric: true),
                  DataColumn(label: Text('Service & Repairs'), numeric: true),
                  DataColumn(label: Text('Tyres'), numeric: true),
                  DataColumn(label: Text('Total Spent'), numeric: true),
                  DataColumn(label: Text('Status')),
                ],
                rows: byVehicle.map((dynamic v) {
                  final Map<dynamic, dynamic> row =
                      v as Map<dynamic, dynamic>;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['vehicle_number'] ?? '—'}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text('${row['vehicle_type'] ?? '—'}')),
                      DataCell(Text('${row['odometer_now'] ?? 0} km')),
                      DataCell(Text(fmtInr(row['diesel_cost']))),
                      DataCell(Text(fmtInr(row['service_cost']))),
                      DataCell(Text(fmtInr(row['tyre_cost']))),
                      DataCell(Text(fmtInr(row['total_spent']),
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${row['status'] ?? 'OK'}',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        if (papersBoard.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Papers Board (Compliance Matrix)',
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
                columnSpacing: 14,
                columns: <DataColumn>[
                  const DataColumn(label: Text('Vehicle No.')),
                  ...paperTypes.map((String pt) => DataColumn(label: Text(pt))),
                ],
                rows: papersBoard.map((dynamic r) {
                  final Map<String, dynamic> row =
                      Map<String, dynamic>.from(r as Map);
                  final Map<dynamic, dynamic> cells =
                      (row['cells'] as Map?) ??
                          (row['papers'] as Map?) ??
                          <dynamic, dynamic>{};

                  Widget cellWidget(String pt) {
                    final dynamic v = cells[pt];
                    if (v == null) {
                      return const Text('—',
                          style: TextStyle(color: Color(0xFFCBD5E1)));
                    }
                    if (v is Map) {
                      final int days =
                          int.tryParse('${v['days_left'] ?? 0}') ?? 0;
                      final String st = '${v['status'] ?? ''}';
                      final Color fg = st == 'expired'
                          ? const Color(0xFF9F1239)
                          : st == 'expiring_soon'
                              ? const Color(0xFF92400E)
                              : const Color(0xFF065F46);
                      final Color bg = st == 'expired'
                          ? const Color(0xFFFFE4E6)
                          : st == 'expiring_soon'
                              ? const Color(0xFFFEF3C7)
                              : const Color(0xFFD1FAE5);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          days < 0 ? '${days.abs()}d ago' : '${days}d',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: fg),
                        ),
                      );
                    }
                    return Text(v.toString());
                  }

                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['vehicle_number']}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      ...paperTypes.map((String pt) => DataCell(cellWidget(pt))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVehiclesMaster() {
    final String cf1Label =
        '${widget.settings['custom_field_1_label'] ?? 'Custom 1'}';
    final String cf2Label =
        '${widget.settings['custom_field_2_label'] ?? 'Custom 2'}';

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        const Text('Vehicles Master & Service Tracker',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          'Update odometer, vehicle type, model year, and service interval; spend & due dates calculate automatically. (${widget.vehiclesSummary.length} vehicles)',
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 10),
        if (widget.vehiclesSummary.isEmpty)
          buildEmptyCard(Icons.local_shipping_outlined, 'No vehicles found',
              'Vehicles in your fleet will appear here.')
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
                dataRowMinHeight: 40,
                dataRowMaxHeight: 46,
                columns: <DataColumn>[
                  const DataColumn(label: Text('Vehicle No.')),
                  const DataColumn(label: Text('Type')),
                  const DataColumn(label: Text('Year'), numeric: true),
                  const DataColumn(label: Text('Cap (t)'), numeric: true),
                  const DataColumn(label: Text('Own / Attached')),
                  const DataColumn(label: Text('Usual Driver')),
                  const DataColumn(label: Text('Odometer Now'), numeric: true),
                  const DataColumn(
                      label: Text('Service Every (km)'), numeric: true),
                  const DataColumn(label: Text('Diesel (₹)'), numeric: true),
                  const DataColumn(
                      label: Text('Service & Repairs (₹)'), numeric: true),
                  const DataColumn(label: Text('Tyres (₹)'), numeric: true),
                  const DataColumn(
                      label: Text('Total Spent (₹)'), numeric: true),
                  const DataColumn(label: Text('Trips'), numeric: true),
                  const DataColumn(label: Text('Trip Freight'), numeric: true),
                  const DataColumn(label: Text('Trip Profit'), numeric: true),
                  const DataColumn(label: Text('Last Service'), numeric: true),
                  const DataColumn(label: Text('Next Service'), numeric: true),
                  const DataColumn(label: Text('Km to Service'), numeric: true),
                  const DataColumn(label: Text('Papers Due')),
                  const DataColumn(label: Text('Status')),
                  DataColumn(label: Text(cf1Label)),
                  DataColumn(label: Text(cf2Label)),
                  const DataColumn(label: Text('Action')),
                ],
                rows: widget.vehiclesSummary.map((Map<String, dynamic> r) {
                  final num tripProfit =
                      num.tryParse('${r['trip_profit'] ?? 0}') ?? 0;
                  final int papersDue =
                      int.tryParse('${r['papers_due_count'] ?? 0}') ?? 0;
                  final String status =
                      '${r['status'] ?? r['service_status'] ?? 'OK'}';
                  final bool isAlert =
                      status == 'Service now' || status == 'Papers due';
                  final bool isWarn = status.startsWith('Service in') ||
                      status == 'Log a Periodic service';

                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${r['vehicle_number'] ?? r['name'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${r['vehicle_type'] ?? '—'}')),
                      DataCell(Text('${r['model_year'] ?? '—'}')),
                      DataCell(Text('${r['capacity_tonnes'] ?? '—'}')),
                      DataCell(Text('${r['ownership_type'] ?? 'Own'}')),
                      DataCell(Text(
                          '${r['usual_driver'] ?? r['driver_name'] ?? '—'}')),
                      DataCell(Text('${r['odometer_now'] ?? 0}')),
                      DataCell(Text('${r['service_interval_km'] ?? 25000}')),
                      DataCell(Text(fmtInr(r['diesel_cost']))),
                      DataCell(Text(fmtInr(r['service_cost']))),
                      DataCell(Text(fmtInr(r['tyre_cost']))),
                      DataCell(Text(fmtInr(r['total_spent']),
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${r['trip_count'] ?? 0}')),
                      DataCell(Text(fmtInr(r['trip_freight']),
                          style: const TextStyle(color: Color(0xFF1D4ED8)))),
                      DataCell(Text(
                        fmtInr(tripProfit),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: tripProfit >= 0
                              ? const Color(0xFF047857)
                              : const Color(0xFFBE123C),
                        ),
                      )),
                      DataCell(Text('${r['last_service_km'] ?? '—'}')),
                      DataCell(Text('${r['next_service_km'] ?? '—'}')),
                      DataCell(Text('${r['km_to_service'] ?? '—'}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: papersDue > 0
                              ? const Color(0xFFFFE4E6)
                              : const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$papersDue',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: papersDue > 0
                                ? const Color(0xFF9F1239)
                                : const Color(0xFF065F46),
                          ),
                        ),
                      )),
                      DataCell(Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isAlert
                              ? const Color(0xFFFFE4E6)
                              : isWarn
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isAlert
                                ? const Color(0xFF9F1239)
                                : isWarn
                                    ? const Color(0xFF92400E)
                                    : const Color(0xFF065F46),
                          ),
                        ),
                      )),
                      DataCell(Text('${r['custom_field_1'] ?? '—'}')),
                      DataCell(Text('${r['custom_field_2'] ?? '—'}')),
                      DataCell(
                        TextButton(
                          onPressed: () => _showEditVehicleProfileSheet(r),
                          child: const Text('Edit'),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showEditVehicleProfileSheet(Map<String, dynamic> v) async {
    final List<String> vTypes = getListOptions(
      widget.lists,
      'vehicle_types',
      const <String>[
        'Tempo / pickup',
        'LCV 4-tyre',
        'Truck 6-tyre',
        'Truck 10-tyre',
        'Truck 12-tyre',
        'Truck 14-tyre',
        'Trailer 18-tyre+',
      ],
    );
    String vType = (v['vehicle_type'] ?? vTypes.first).toString();
    if (!vTypes.contains(vType)) vType = vTypes.first;
    String ownType = (v['ownership_type'] ?? 'Own').toString();
    final TextEditingController yearCtrl =
        TextEditingController(text: '${v['model_year'] ?? ''}');
    final TextEditingController capCtrl =
        TextEditingController(text: '${v['capacity_tonnes'] ?? ''}');
    final TextEditingController driverCtrl = TextEditingController(
        text: '${v['usual_driver'] ?? v['driver_name'] ?? ''}');
    final TextEditingController odoCtrl =
        TextEditingController(text: '${v['odometer_now'] ?? 0}');
    final TextEditingController svcIntCtrl =
        TextEditingController(text: '${v['service_interval_km'] ?? 25000}');
    final TextEditingController cf1Ctrl =
        TextEditingController(text: '${v['custom_field_1'] ?? ''}');
    final TextEditingController cf2Ctrl =
        TextEditingController(text: '${v['custom_field_2'] ?? ''}');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Edit Vehicle · ${v['vehicle_number'] ?? ''}',
          fields: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: vType,
                    decoration: sheetDec('Vehicle Type'),
                    items: vTypes
                        .map((String t) =>
                            DropdownMenuItem<String>(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (String? val) =>
                        setModal(() => vType = val ?? vType),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: ownType == 'Attached' ? 'Attached' : 'Own',
                    decoration: sheetDec('Ownership'),
                    items: const <String>['Own', 'Attached']
                        .map((String t) =>
                            DropdownMenuItem<String>(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (String? val) =>
                        setModal(() => ownType = val ?? ownType),
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: yearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Model Year')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: capCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Capacity (Tonnes)')),
                ),
              ],
            ),
            TextField(
                controller: driverCtrl,
                decoration: sheetDec('Usual Driver')),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: odoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Odometer (km)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: svcIntCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Service Every (km)')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: cf1Ctrl,
                      decoration: sheetDec('Custom Field 1')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: cf2Ctrl,
                      decoration: sheetDec('Custom Field 2')),
                ),
              ],
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              final String vid = '${v['vehicle_id'] ?? v['id'] ?? ''}';
              if (vid.isEmpty) return;
              await widget.repo.saveVehicleProfile(vid, <String, dynamic>{
                'vehicle_type': vType,
                'ownership_type': ownType,
                if (yearCtrl.text.trim().isNotEmpty)
                  'model_year': int.tryParse(yearCtrl.text.trim()),
                if (capCtrl.text.trim().isNotEmpty)
                  'capacity_tonnes': num.tryParse(capCtrl.text.trim()),
                'usual_driver': driverCtrl.text.trim(),
                'driver_name': driverCtrl.text.trim(),
                'odometer_now': num.tryParse(odoCtrl.text) ?? 0,
                'service_interval_km': num.tryParse(svcIntCtrl.text) ?? 25000,
                'custom_field_1': cf1Ctrl.text.trim(),
                'custom_field_2': cf2Ctrl.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Vehicle Profile'),
          ),
        ),
      ),
    );
  }

  Widget _buildProfitHeatmap() {
    final Map<String, dynamic> kpis =
        (widget.analytics['kpis'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final List<dynamic> vRows =
        (widget.analytics['vehicles'] as List?) ?? <dynamic>[];
    final List<dynamic> months =
        (widget.analytics['months'] as List?) ?? <dynamic>[];
    final List<dynamic> breakdown =
        (widget.analytics['cost_breakdown'] as List?) ?? <dynamic>[];
    final Map<String, dynamic> heatmap =
        (widget.analytics['heatmap'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final List<dynamic> hMonths =
        (heatmap['months'] as List?) ?? <dynamic>[];
    final List<dynamic> hRows = (heatmap['rows'] as List?) ?? <dynamic>[];
    final List<dynamic> insights =
        (widget.analytics['insights'] as List?) ?? <dynamic>[];
    final num netProfit = num.tryParse('${kpis['net_profit'] ?? 0}') ?? 0;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            const Text(
              'Window:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            for (final int m in <int>[3, 6, 12])
              ChoiceChip(
                label: Text('${m}M'),
                selected: widget.monthsWindow == m,
                onSelected: (_) => widget.onMonthsChange(m),
              ),
            OutlinedButton.icon(
              onPressed: vRows.isEmpty
                  ? null
                  : () => exportCsvAndShare(
                        context: context,
                        filename: 'fleet-profit-${widget.monthsWindow}m.csv',
                        headers: const <String>[
                          'Vehicle',
                          'Revenue',
                          'Total Cost',
                          'Fixed Cost',
                          'Net Profit',
                          'Profit/km',
                          'Margin %',
                          'Status',
                        ],
                        rows: vRows.map((dynamic r) {
                          final Map<String, dynamic> row =
                              Map<String, dynamic>.from(r as Map);
                          return <dynamic>[
                            row['vehicle_number'] ?? '',
                            row['revenue'] ?? 0,
                            row['total_cost'] ?? 0,
                            row['fixed_cost'] ?? 0,
                            row['net_profit'] ?? 0,
                            row['profit_per_km'] ?? 0,
                            row['margin_pct'] ?? 0,
                            row['status'] ?? '',
                          ];
                        }).toList(),
                      ),
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('CSV'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.1,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard('Total Revenue', fmtInr(kpis['total_revenue']),
                Colors.green.shade700),
            buildKpiCard(
                'Total Costs', fmtInr(kpis['total_cost']), Colors.red.shade700),
            buildKpiCard(
              'Net Profit (${kpis['margin_pct'] ?? 0}%)',
              fmtInr(netProfit),
              netProfit >= 0 ? Colors.green.shade700 : Colors.red.shade700,
            ),
            buildKpiCard('Profit / km', '₹${kpis['profit_per_km'] ?? 0}',
                Colors.blue.shade700),
          ],
        ),
        if (breakdown.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text(
            'Where the Money Goes',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: breakdown.map((dynamic c) {
                final Map<String, dynamic> item =
                    Map<String, dynamic>.from(c as Map);
                final double pct =
                    (num.tryParse('${item['pct'] ?? 0}') ?? 0).toDouble();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text('${item['label']}',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                          Text('${fmtInr(item['amount'])} (${pct.toStringAsFixed(1)}%)',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFF64748B))),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: (pct / 100).clamp(0.0, 1.0),
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (insights.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Insights',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ...insights.map(
            (dynamic msg) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text('• $msg', style: const TextStyle(fontSize: 12)),
              ),
            ),
          ),
        ],
        if (months.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Month by Month P&L',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ...months.reversed.map((dynamic m) {
            final Map<String, dynamic> row =
                Map<String, dynamic>.from(m as Map);
            final num p = num.tryParse('${row['net_profit'] ?? 0}') ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${row['label']} · ${row['status'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Rev ${fmtInr(row['revenue'])} · Cost ${fmtInr(row['total_cost'])} · Fixed ${fmtInr(row['fixed_cost'])}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Text(
                  fmtInr(p),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: p >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 14),
        const Text('Vehicles by Profit',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (vRows.isEmpty)
          buildEmptyCard(Icons.local_shipping_outlined, 'No vehicle profit data',
              'Log trips, fuel, or fixed costs to see per-vehicle profit.')
        else
          ...vRows.map((dynamic r) {
            final Map<String, dynamic> row =
                Map<String, dynamic>.from(r as Map);
            final num p = num.tryParse('${row['net_profit'] ?? 0}') ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('${row['vehicle_number'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Rev ${fmtInr(row['revenue'])} · Cost ${fmtInr(row['total_cost'])} · ${row['margin_pct'] ?? 0}% (${row['status'] ?? ''})',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Text(
                  fmtInr(p),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ),
            );
          }),
        if (hRows.isNotEmpty && hMonths.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Profit Heatmap (Vehicle × Month)',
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
                columnSpacing: 14,
                columns: <DataColumn>[
                  const DataColumn(label: Text('Vehicle')),
                  ...hMonths.map((dynamic m) => DataColumn(
                      label: Text('${(m as Map)['label']}'), numeric: true)),
                  const DataColumn(label: Text('Total'), numeric: true),
                ],
                rows: hRows.map((dynamic r) {
                  final Map<String, dynamic> row =
                      Map<String, dynamic>.from(r as Map);
                  final Map<dynamic, dynamic> cells =
                      (row['cells'] as Map?) ?? <dynamic, dynamic>{};
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['vehicle_number']}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      ...hMonths.map((dynamic m) {
                        final String k = '${(m as Map)['key']}';
                        final num val =
                            num.tryParse('${cells[k] ?? 0}') ?? 0;
                        return DataCell(Text(
                          val == 0 ? '—' : fmtInr(val),
                          style: TextStyle(
                            color: val > 0
                                ? Colors.green.shade700
                                : (val < 0 ? Colors.red.shade700 : Colors.grey),
                            fontWeight: FontWeight.w600,
                          ),
                        ));
                      }),
                      DataCell(Text(fmtInr(row['total_profit']),
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFixedCosts() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Fixed Costs (${widget.fixedCosts.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () async {
                    final List<Map<String, String>> rows =
                        await pickAndParseCsv();
                    if (rows.isEmpty || !mounted) return;
                    final Map<String, String> byNum = <String, String>{};
                    for (final Vehicle v in widget.vehicles) {
                      byNum[vehicleLabel(v).trim().toUpperCase()] = v.id;
                      byNum[v.name.trim().toUpperCase()] = v.id;
                    }
                    int ok = 0;
                    for (final Map<String, String> r in rows) {
                      final String vn =
                          (r['vehicle_number'] ?? r['vehicle'] ?? '')
                              .trim()
                              .toUpperCase();
                      final String? vid = byNum[vn];
                      if (vid == null) continue;
                      await widget.repo.addFixedCost(<String, dynamic>{
                        'vehicle_id': vid,
                        'cost_head': r['cost_head'] ?? 'Other',
                        'billing_cycle':
                            (r['billing_cycle'] ?? '').toLowerCase() == 'yearly'
                                ? 'yearly'
                                : 'monthly',
                        'amount': num.tryParse(r['amount'] ?? '0') ?? 0,
                        'notes': r['notes'] ?? '',
                        'is_active': true,
                      });
                      ok++;
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Imported $ok fixed costs')),
                      );
                    }
                    await widget.onRefresh();
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Import'),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  onPressed: _showAddFixedCostSheet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.fixedCosts.isEmpty)
          buildEmptyCard(Icons.account_balance_outlined, 'No fixed costs added',
              'Add Vehicle EMI, Insurance (÷12), Permits & Fixed Driver Salary.')
        else
          ...widget.fixedCosts.map(
            (Map<String, dynamic> fc) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${fc['vehicle_number']} · ${fc['cost_head']}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    '${fc['billing_cycle']} · ${fmtInr(fc['per_month_amount'])}/mo'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    await widget.repo.deleteFixedCost(fc['id']);
                    await widget.onRefresh();
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProfitAndLossHub() {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(value: 0, label: Text('Profit & Heatmap')),
              ButtonSegment<int>(value: 1, label: Text('Fixed Costs')),
              ButtonSegment<int>(value: 2, label: Text('Date P&L')),
            ],
            selected: <int>{_pnlMode},
            onSelectionChanged: (Set<int> s) =>
                setState(() => _pnlMode = s.first),
          ),
        ),
        Expanded(
          child: switch (_pnlMode) {
            0 => _buildProfitHeatmap(),
            1 => _buildFixedCosts(),
            _ => _buildDatePnL(),
          },
        ),
      ],
    );
  }

  Widget _buildDatePnL() {
    num rev = 0;
    num exp = 0;
    num net = 0;
    for (final Map<String, dynamic> r in widget.pnlRows) {
      rev += num.tryParse('${r['total_revenue'] ?? 0}') ?? 0;
      exp += num.tryParse('${r['total_expense'] ?? 0}') ?? 0;
      net += num.tryParse('${r['net_profit'] ?? 0}') ?? 0;
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.45,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard('Revenue', fmtInr(rev), Colors.green.shade700),
            buildKpiCard('Expense', fmtInr(exp), Colors.red.shade700),
            buildKpiCard('Net P&L', fmtInr(net),
                net >= 0 ? Colors.green.shade700 : Colors.red.shade700),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.pnlRows.isEmpty)
          buildEmptyCard(Icons.analytics_outlined, 'No P&L data',
              'Log trips, diesel, service or fixed costs to see vehicle P&L.')
        else
          ...widget.pnlRows.map((Map<String, dynamic> r) {
            final num np = num.tryParse('${r['net_profit'] ?? 0}') ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('${r['vehicle_number'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Rev ${fmtInr(r['total_revenue'])} · Diesel ${fmtInr(r['diesel_cost'])} · Svc ${fmtInr(r['service_cost'])} · Fixed ${fmtInr(r['fixed_cost'])}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Text(
                  fmtInr(np),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color:
                        np >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDieselOnly() {
    double totalLitres = 0;
    double totalSpend = 0;
    double totalKm = 0;
    double mileageLitres = 0;
    for (final Map<String, dynamic> d in widget.dieselLogs) {
      final double l = (num.tryParse('${d['litres'] ?? 0}') ?? 0).toDouble();
      final double amt =
          (num.tryParse('${d['total_amount'] ?? 0}') ?? 0).toDouble();
      final double km =
          (num.tryParse('${d['km_since_last_fill'] ?? 0}') ?? 0).toDouble();
      totalLitres += l;
      totalSpend += amt;
      if (km > 0) {
        totalKm += km;
        mileageLitres += l;
      }
    }
    final String avgMileage = mileageLitres > 0
        ? '${(totalKm / mileageLitres).toStringAsFixed(2)} km/L'
        : '—';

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
            buildKpiCard('Total Litres', '${totalLitres.toStringAsFixed(0)} L',
                Colors.blueGrey.shade800),
            buildKpiCard(
                'Total Diesel Spend', fmtInr(totalSpend), Colors.blue.shade700),
            buildKpiCard('Avg Mileage', avgMileage, Colors.indigo.shade700),
            buildKpiCard('Logged Fills', '${widget.dieselLogs.length}',
                Colors.teal.shade700),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Diesel Log (${widget.dieselLogs.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: widget.dieselLogs.isEmpty
                      ? null
                      : () => exportCsvAndShare(
                            context: context,
                            filename: 'diesel-log.csv',
                            headers: const <String>[
                              'Date',
                              'Vehicle',
                              'Odometer',
                              'Litres',
                              'Rate',
                              'Amount',
                              'Pump',
                              'Km Since Last Fill',
                              'Mileage',
                            ],
                            rows: widget.dieselLogs
                                .map((Map<String, dynamic> d) => <dynamic>[
                                      '${d['log_date'] ?? ''}'.split('T').first,
                                      d['vehicle_number'] ?? '',
                                      d['odometer'] ?? 0,
                                      d['litres'] ?? 0,
                                      d['rate_per_litre'] ?? 0,
                                      d['total_amount'] ?? 0,
                                      d['pump_place'] ?? '',
                                      d['km_since_last_fill'] ?? '',
                                      d['mileage_kmpl'] ?? '',
                                    ])
                                .toList(),
                          ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('CSV'),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  onPressed: _showAddDieselSheet,
                  icon: const Icon(Icons.local_gas_station_rounded, size: 18),
                  label: const Text('Log'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.dieselLogs.isEmpty)
          buildEmptyCard(Icons.local_gas_station_outlined,
              'No diesel fills logged yet', 'Tap Log to record fuel.')
        else
          ...widget.dieselLogs.take(40).map(
                (Map<String, dynamic> d) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    title: Text(
                        '${d['vehicle_number'] ?? ''} · ${d['litres']} L @ ₹${d['rate_per_litre'] ?? 0}/L',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${fmtDate(d['log_date'])} · Odo ${d['odometer']} km · ${fmtInr(d['total_amount'])}\nPump: ${d['pump_place'] ?? '—'} · +${d['km_since_last_fill'] ?? '—'} km · ${d['mileage_kmpl'] != null ? '${d['mileage_kmpl']} km/L' : '—'}'),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        await widget.repo.deleteDieselLog(d['id']);
                        await widget.onRefresh();
                      },
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildServiceOnly() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Service & Repairs (${widget.serviceJobs.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddServiceSheet,
              icon: const Icon(Icons.build_rounded, size: 18),
              label: const Text('Log Service'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.serviceJobs.isEmpty)
          buildEmptyCard(Icons.build_outlined, 'No service jobs logged',
              'Tap Log Service to record repairs & maintenance.')
        else
          ...widget.serviceJobs.take(40).map(
                (Map<String, dynamic> s) {
                  final bool hasBill =
                      '${s['bill_url'] ?? s['receipt_url'] ?? ''}'.isNotEmpty;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      title: Text(
                          '${s['vehicle_number'] ?? ''} · ${s['work_type']}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${fmtDate(s['service_date'])} · Odo ${s['odometer'] ?? '—'} km · ${s['garage_name'] ?? '—'}\nParts ${fmtInr(s['parts_cost'])} + Labour ${fmtInr(s['labour_cost'])} = ${fmtInr(s['total_cost'])}${hasBill ? ' · Bill attached' : ''}'),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          await widget.repo.deleteServiceJob(s['id']);
                          await widget.onRefresh();
                        },
                      ),
                    ),
                  );
                },
              ),
      ],
    );
  }

  Widget _buildTyresOnly() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Tyres (${widget.tyres.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddTyreSheet,
              icon: const Icon(Icons.tire_repair_rounded, size: 18),
              label: const Text('Add Tyre'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.tyres.isEmpty)
          buildEmptyCard(Icons.tire_repair_outlined, 'No tyres logged yet',
              'Track tyre serials, positions, cost & expected life km.')
        else
          ...widget.tyres.map((Map<String, dynamic> t) {
            final String installedOn =
                '${t['installed_date'] ?? ''}'.split('T').first;
            final String lifePct = t['life_used_pct'] != null
                ? '${t['life_used_pct']}%'
                : '—';
            final String perKm = t['cost_per_km'] != null
                ? '₹${t['cost_per_km']}/km'
                : '—';
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                    '${t['vehicle_number'] ?? ''} · ${t['position'] ?? ''} (${t['tyre_type'] ?? 'New'})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    '${t['brand_model'] ?? '—'} · Fitted ${installedOn.isEmpty ? '—' : installedOn} @ ${t['odometer_at_install'] ?? 0} km · ${fmtInr(t['cost'])}\nRun ${t['km_run'] ?? 0} km · Life $lifePct · Left ${t['km_left'] ?? t['expected_life_km'] ?? 90000} km · $perKm · ${t['status'] ?? 'Active'}'),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    await widget.repo.deleteTyre(t['id']);
                    await widget.onRefresh();
                  },
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDocumentsOnly() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Documents / Papers (${widget.documents.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddDocumentSheet,
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('Add Paper'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.documents.isEmpty)
          buildEmptyCard(Icons.description_outlined, 'No papers added yet',
              'Track Insurance, Permits, Fitness, PUC & Road Tax expiry.')
        else
          ...widget.documents.map((Map<String, dynamic> doc) {
            final bool hasFile =
                '${doc['file_url'] ?? doc['document_url'] ?? ''}'.isNotEmpty;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                    '${doc['vehicle_number'] ?? ''} · ${doc['doc_type']}${doc['document_number'] != null && '${doc['document_number']}'.isNotEmpty ? ' (#${doc['document_number']})' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Renewed: ${fmtDate(doc['issue_date'])} · Valid ${doc['valid_months'] ?? 12}m · Paid ${fmtInr(doc['amount'])}\nDue: ${fmtDate(doc['expiry_date'])} (${doc['days_left'] ?? '—'}d) · ${doc['status'] ?? 'Active'}${hasFile ? ' · File attached' : ''}'),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    await widget.repo.deleteDocument(doc['id']);
                    await widget.onRefresh();
                  },
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildExpendituresOnly() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Other Expenses (${widget.expenditures.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddExpenditureSheet,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Expense'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.expenditures.isEmpty)
          buildEmptyCard(Icons.receipt_long_outlined, 'No other expenses',
              'Log Toll, Challan, Parking or Misc expenses.')
        else
          ...widget.expenditures.take(40).map((Map<String, dynamic> e) {
                final String notes = '${e['notes'] ?? ''}'.trim();
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    title: Text(
                        '${e['vehicle_number'] ?? ''} · ${e['category']}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${fmtDate(e['expense_date'])} · ${e['payment_mode'] ?? 'Cash'} · ${fmtInr(e['amount'])}${notes.isNotEmpty ? '\n$notes' : ''}'),
                    isThreeLine: notes.isNotEmpty,
                    trailing: IconButton(
                      icon:
                          const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        await widget.repo.deleteExpenditure(e['id']);
                        await widget.onRefresh();
                      },
                    ),
                  ),
                );
              }),
      ],
    );
  }

  Widget _buildRevenuesOnly() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Text(
            'Note: Trip freight from Trips Register is already included in P&L. Log only extra / non-trip income here.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Revenues (${widget.revenues.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddRevenueSheet,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Revenue'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.revenues.isEmpty)
          buildEmptyCard(Icons.payments_outlined, 'No extra revenues',
              'Log ad-hoc hire or non-trip vehicle income.')
        else
          ...widget.revenues.take(30).map((Map<String, dynamic> r) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${r['vehicle_number'] ?? ''} · ${r['source']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${fmtDate(r['revenue_date'])} · ${fmtInr(r['amount'])}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      await widget.repo.deleteRevenue(r['id']);
                      await widget.onRefresh();
                    },
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildListsAndSettings() {
    final List<(String, String)> listMeta = <(String, String)>[
      ('vehicle_types', 'Vehicle Types'),
      ('service_work_types', 'Service Work Types'),
      ('tyre_positions', 'Tyre Positions'),
      ('paper_types', 'Paper / Document Types'),
      ('trip_expense_heads', 'Trip Expense Heads'),
      ('paid_by_modes', 'Paid By Modes'),
      ('crew_roles', 'Crew Roles'),
      ('driver_payment_modes', 'Driver Payment Modes'),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Card(
          child: ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Profit & Alert Settings',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              'Company: ${widget.settings['company_name'] ?? 'Your Company'}\nTarget Margin: ${widget.settings['target_margin_pct'] ?? 12}% · Paper Alert: ${widget.settings['papers_due_within_days'] ?? 30}d · Service Alert: ${widget.settings['service_due_within_km'] ?? 1000} km · POD Chase: ${widget.settings['pod_chase_after_days'] ?? 7}d',
            ),
            isThreeLine: true,
            trailing: FilledButton.tonal(
              onPressed: _showSettingsSheet,
              child: const Text('Edit'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Configurable Lists',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        ...listMeta.map(((String, String) meta) {
          final List<dynamic> items =
              (widget.lists[meta.$1] as List?) ?? <dynamic>[];
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(meta.$2,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w700)),
              subtitle: Text(
                items.isEmpty ? 'No items' : items.join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: TextButton(
                onPressed: () => _showEditListSheet(meta.$1, meta.$2, items),
                child: const Text('Edit'),
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _showEditListSheet(
    String key,
    String title,
    List<dynamic> initialItems,
  ) async {
    final TextEditingController ctrl = TextEditingController(
      text: initialItems.map((dynamic e) => e.toString()).join('\n'),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Edit $title',
        fields: <Widget>[
          TextField(
            controller: ctrl,
            maxLines: 8,
            decoration: sheetDec('One item per line'),
          ),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            final List<String> updated = ctrl.text
                .split('\n')
                .map((String s) => s.trim())
                .where((String s) => s.isNotEmpty)
                .toList();
            await widget.repo.saveLists(<String, dynamic>{
              ...widget.lists,
              key: updated,
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save List'),
        ),
      ),
    );
  }

  String _defaultVid() {
    if (widget.selectedVehicleId.isNotEmpty &&
        widget.vehicles.any((Vehicle v) => v.id == widget.selectedVehicleId)) {
      return widget.selectedVehicleId;
    }
    return widget.vehicles.isNotEmpty ? widget.vehicles.first.id : '';
  }

  Future<void> _showAddFixedCostSheet() async {
    String vid = _defaultVid();
    String head = 'Vehicle EMI';
    String cycle = 'monthly';
    final TextEditingController amtCtrl = TextEditingController();
    final TextEditingController fromCtrl = TextEditingController();
    final TextEditingController toCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Add Fixed Cost',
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
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: head,
              decoration: sheetDec('Cost Head *'),
              items: const <String>[
                'Vehicle EMI',
                'Insurance',
                'Road tax and permits',
                'Driver salary',
                'Helper salary',
                'Parking',
                'Office share',
                'GPS tracker',
                'Other',
              ]
                  .map((String h) =>
                      DropdownMenuItem<String>(value: h, child: Text(h)))
                  .toList(),
              onChanged: (String? v) => setModal(() => head = v ?? head),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: cycle,
              decoration: sheetDec('Billing Cycle'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                    value: 'monthly', child: Text('Monthly')),
                DropdownMenuItem<String>(
                    value: 'yearly', child: Text('Yearly (÷ 12)')),
              ],
              onChanged: (String? v) => setModal(() => cycle = v ?? cycle),
            ),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: sheetDec('Amount (₹) *'),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: fromCtrl,
                    decoration: sheetDec('From (YYYY-MM-DD)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: toCtrl,
                    decoration: sheetDec('To (YYYY-MM-DD)'),
                  ),
                ),
              ],
            ),
            TextField(
              controller: notesCtrl,
              decoration: sheetDec('Notes (optional)'),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addFixedCost(<String, dynamic>{
                'vehicle_id': vid,
                'cost_head': head,
                'billing_cycle': cycle,
                'amount': num.tryParse(amtCtrl.text) ?? 0,
                if (fromCtrl.text.trim().isNotEmpty)
                  'effective_from': fromCtrl.text.trim(),
                if (toCtrl.text.trim().isNotEmpty)
                  'effective_to': toCtrl.text.trim(),
                if (notesCtrl.text.trim().isNotEmpty)
                  'notes': notesCtrl.text.trim(),
                'is_active': true,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Fixed Cost'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddDieselSheet() async {
    String vid = _defaultVid();
    final TextEditingController odoCtrl = TextEditingController();
    final TextEditingController litresCtrl = TextEditingController();
    final TextEditingController rateCtrl = TextEditingController();
    final TextEditingController pumpCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Log Diesel Fill',
        fields: <Widget>[
          DropdownButtonFormField<String>(
              isExpanded: true,
            value: vid,
            decoration: sheetDec('Vehicle *'),
            items: widget.vehicles
                .map((Vehicle v) => DropdownMenuItem<String>(
                    value: v.id, child: Text(vehicleLabel(v))))
                .toList(),
            onChanged: (String? v) => vid = v ?? '',
          ),
          TextField(
              controller: odoCtrl,
              keyboardType: TextInputType.number,
              decoration: sheetDec('Odometer (km) *')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: litresCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Litres *')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: rateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Rate (₹/L) *')),
              ),
            ],
          ),
          TextField(
              controller: pumpCtrl,
              decoration: sheetDec('Pump / Place (optional)')),
          TextField(
              controller: notesCtrl,
              decoration: sheetDec('Notes (optional)')),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            if (vid.isEmpty) return;
            await widget.repo.addDieselLog(<String, dynamic>{
              'vehicle_id': vid,
              'log_date': DateTime.now().toIso8601String().substring(0, 10),
              'odometer': num.tryParse(odoCtrl.text) ?? 0,
              'litres': num.tryParse(litresCtrl.text) ?? 0,
              'rate_per_litre': num.tryParse(rateCtrl.text) ?? 0,
              if (pumpCtrl.text.trim().isNotEmpty)
                'pump_place': pumpCtrl.text.trim(),
              if (notesCtrl.text.trim().isNotEmpty)
                'notes': notesCtrl.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save Diesel'),
        ),
      ),
    );
  }

  Future<void> _showAddServiceSheet() async {
    String vid = _defaultVid();
    final List<String> workTypes = getListOptions(
      widget.lists,
      'service_work_types',
      const <String>[
        'Periodic service',
        'Engine work',
        'Clutch and gearbox',
        'Brakes',
        'Suspension and springs',
        'Electrical',
        'Body and painting',
        'Battery',
        'Other',
      ],
    );
    String workType = workTypes.first;
    Uint8List? fileBytes;
    String? fileName;
    final TextEditingController odoCtrl = TextEditingController();
    final TextEditingController garageCtrl = TextEditingController();
    final TextEditingController partsCtrl = TextEditingController();
    final TextEditingController labourCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Log Service / Repair',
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
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: workType,
              decoration: sheetDec('Work Type *'),
              items: workTypes
                  .map((String w) =>
                      DropdownMenuItem<String>(value: w, child: Text(w)))
                  .toList(),
              onChanged: (String? v) =>
                  setModal(() => workType = v ?? workType),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: odoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Odometer (km)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: garageCtrl,
                      decoration: sheetDec('Garage / Workshop')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: partsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Parts Cost (₹)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: labourCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Labour Cost (₹)')),
                ),
              ],
            ),
            TextField(
                controller: notesCtrl,
                decoration: sheetDec('Notes (optional)')),
            ReceiptFilePickerRow(
              fileName: fileName,
              onPicked: (Uint8List b, String n) => setModal(() {
                fileBytes = b;
                fileName = n;
              }),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addServiceJob(
                <String, dynamic>{
                  'vehicle_id': vid,
                  'service_date':
                      DateTime.now().toIso8601String().substring(0, 10),
                  'work_type': workType,
                  if (odoCtrl.text.trim().isNotEmpty)
                    'odometer': num.tryParse(odoCtrl.text) ?? 0,
                  if (garageCtrl.text.trim().isNotEmpty)
                    'garage': garageCtrl.text.trim(),
                  'parts_cost': num.tryParse(partsCtrl.text) ?? 0,
                  'labour_cost': num.tryParse(labourCtrl.text) ?? 0,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                },
                fileBytes: fileBytes,
                fileName: fileName,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Service'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddDocumentSheet() async {
    String vid = _defaultVid();
    final List<String> paperTypes = getListOptions(
      widget.lists,
      'paper_types',
      const <String>[
        'Insurance',
        'National permit',
        'State permit',
        'Fitness',
        'PUC',
        'Road tax',
        'Goods authorisation',
      ],
    );
    String docType = paperTypes.first;
    Uint8List? fileBytes;
    String? fileName;
    final TextEditingController docNoCtrl = TextEditingController();
    final TextEditingController provCtrl = TextEditingController();
    final TextEditingController issueCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final TextEditingController validMonthsCtrl =
        TextEditingController(text: '12');
    final TextEditingController expCtrl = TextEditingController(
      text: DateTime.now()
          .add(const Duration(days: 365))
          .toIso8601String()
          .substring(0, 10),
    );
    final TextEditingController amtCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Add Vehicle Paper / Document',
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
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: docType,
              decoration: sheetDec('Paper Type *'),
              items: paperTypes
                  .map((String t) =>
                      DropdownMenuItem<String>(value: t, child: Text(t)))
                  .toList(),
              onChanged: (String? v) => setModal(() => docType = v ?? docType),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: docNoCtrl,
                      decoration: sheetDec('Document No.')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: provCtrl,
                      decoration: sheetDec('Provider / RTO')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: issueCtrl,
                      decoration: sheetDec('Renewed On (YYYY-MM-DD)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: validMonthsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Valid (months)'),
                    onChanged: (String val) {
                      final int m = int.tryParse(val.trim()) ?? 0;
                      final DateTime? base = DateTime.tryParse(issueCtrl.text.trim());
                      if (m > 0 && base != null) {
                        final DateTime next =
                            DateTime(base.year, base.month + m, base.day);
                        expCtrl.text =
                            next.toIso8601String().substring(0, 10);
                      }
                    },
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: expCtrl,
                      decoration: sheetDec('Due Date (YYYY-MM-DD)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: amtCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Paid (₹)')),
                ),
              ],
            ),
            TextField(
                controller: notesCtrl,
                decoration: sheetDec('Notes (optional)')),
            ReceiptFilePickerRow(
              fileName: fileName,
              onPicked: (Uint8List b, String n) => setModal(() {
                fileBytes = b;
                fileName = n;
              }),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addDocument(
                <String, dynamic>{
                  'vehicle_id': vid,
                  'doc_type': docType,
                  if (docNoCtrl.text.trim().isNotEmpty)
                    'document_number': docNoCtrl.text.trim(),
                  if (provCtrl.text.trim().isNotEmpty)
                    'provider_or_authority': provCtrl.text.trim(),
                  'issue_date': issueCtrl.text.trim(),
                  'valid_months': int.tryParse(validMonthsCtrl.text) ?? 12,
                  'expiry_date': expCtrl.text.trim(),
                  'amount': num.tryParse(amtCtrl.text) ?? 0,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                },
                fileBytes: fileBytes,
                fileName: fileName,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Paper'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddTyreSheet() async {
    String vid = _defaultVid();
    String tyreType = 'New';
    final List<String> posOptions = getListOptions(
      widget.lists,
      'tyre_positions',
      const <String>[
        'Front Left',
        'Front Right',
        'Rear Outer Left',
        'Rear Outer Right',
        'Rear Inner Left',
        'Rear Inner Right',
        'Stepney',
      ],
    );
    String position = posOptions.first;
    Uint8List? fileBytes;
    String? fileName;
    final TextEditingController brandCtrl = TextEditingController();
    final TextEditingController serialCtrl = TextEditingController();
    final TextEditingController fittedDateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final TextEditingController odoCtrl = TextEditingController();
    final TextEditingController lifeCtrl = TextEditingController(text: '90000');
    final TextEditingController costCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Log Tyre',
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
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: position,
                    decoration: sheetDec('Position *'),
                    items: posOptions
                        .map((String p) =>
                            DropdownMenuItem<String>(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (String? v) =>
                        setModal(() => position = v ?? position),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
              isExpanded: true,
                    value: tyreType,
                    decoration: sheetDec('Type'),
                    items: const <String>['New', 'Retread']
                        .map((String t) =>
                            DropdownMenuItem<String>(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (String? v) =>
                        setModal(() => tyreType = v ?? tyreType),
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: brandCtrl,
                      decoration: sheetDec('Brand / Model')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: serialCtrl,
                      decoration: sheetDec('Serial No.')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: odoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Install Odo (km)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: lifeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Expected Life (km)')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: fittedDateCtrl,
                      decoration: sheetDec('Fitted On (YYYY-MM-DD)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: costCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Price (₹)')),
                ),
              ],
            ),
            TextField(
                controller: notesCtrl,
                decoration: sheetDec('Notes (optional)')),
            ReceiptFilePickerRow(
              fileName: fileName,
              onPicked: (Uint8List b, String n) => setModal(() {
                fileBytes = b;
                fileName = n;
              }),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addTyre(
                <String, dynamic>{
                  'vehicle_id': vid,
                  'position': position,
                  'tyre_type': tyreType,
                  'brand_model': brandCtrl.text.trim(),
                  if (serialCtrl.text.trim().isNotEmpty)
                    'serial_number': serialCtrl.text.trim(),
                  'installed_date': fittedDateCtrl.text.trim().isNotEmpty
                      ? fittedDateCtrl.text.trim()
                      : DateTime.now().toIso8601String().substring(0, 10),
                  if (odoCtrl.text.trim().isNotEmpty)
                    'odometer_at_install': num.tryParse(odoCtrl.text) ?? 0,
                  'expected_life_km': num.tryParse(lifeCtrl.text) ?? 90000,
                  'cost': num.tryParse(costCtrl.text) ?? 0,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                },
                fileBytes: fileBytes,
                fileName: fileName,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Tyre'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddExpenditureSheet() async {
    String vid = _defaultVid();
    final List<String> catOptions = getListOptions(
      widget.lists,
      'expense_categories',
      const <String>[
        'Toll',
        'Loading / Unloading',
        'Police / RTO Challan',
        'Parking',
        'Driver Bata',
        'Other',
      ],
    );
    final List<String> modeOptions = getListOptions(
      widget.lists,
      'paid_by_modes',
      const <String>['Cash', 'UPI', 'Bank', 'Fastag', 'Driver'],
    );
    String category = catOptions.first;
    String mode = modeOptions.first;
    Uint8List? fileBytes;
    String? fileName;
    final TextEditingController amtCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Log Other Expense',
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
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: category,
              decoration: sheetDec('Category *'),
              items: catOptions
                  .map((String c) =>
                      DropdownMenuItem<String>(value: c, child: Text(c)))
                  .toList(),
              onChanged: (String? v) =>
                  setModal(() => category = v ?? category),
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
                    value: mode,
                    decoration: sheetDec('Mode'),
                    items: modeOptions
                        .map((String m) =>
                            DropdownMenuItem<String>(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (String? v) => setModal(() => mode = v ?? mode),
                  ),
                ),
              ],
            ),
            TextField(
                controller: notesCtrl,
                decoration: sheetDec('Notes (optional)')),
            ReceiptFilePickerRow(
              fileName: fileName,
              onPicked: (Uint8List b, String n) => setModal(() {
                fileBytes = b;
                fileName = n;
              }),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (vid.isEmpty) return;
              await widget.repo.addExpenditure(
                <String, dynamic>{
                  'vehicle_id': vid,
                  'expense_date':
                      DateTime.now().toIso8601String().substring(0, 10),
                  'category': category,
                  'amount': num.tryParse(amtCtrl.text) ?? 0,
                  'payment_mode': mode,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                },
                fileBytes: fileBytes,
                fileName: fileName,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Expense'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddRevenueSheet() async {
    String vid = _defaultVid();
    final TextEditingController srcCtrl =
        TextEditingController(text: 'Ad-hoc Hire');
    final TextEditingController amtCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Log Extra Revenue',
        fields: <Widget>[
          DropdownButtonFormField<String>(
              isExpanded: true,
            value: vid,
            decoration: sheetDec('Vehicle *'),
            items: widget.vehicles
                .map((Vehicle v) => DropdownMenuItem<String>(
                    value: v.id, child: Text(vehicleLabel(v))))
                .toList(),
            onChanged: (String? v) => vid = v ?? '',
          ),
          TextField(
              controller: srcCtrl,
              decoration: sheetDec('Source *')),
          TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: sheetDec('Amount (₹) *')),
          TextField(
              controller: notesCtrl,
              decoration: sheetDec('Notes (optional)')),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            if (vid.isEmpty) return;
            await widget.repo.addRevenue(<String, dynamic>{
              'vehicle_id': vid,
              'revenue_date': DateTime.now().toIso8601String().substring(0, 10),
              'source': srcCtrl.text.trim(),
              'amount': num.tryParse(amtCtrl.text) ?? 0,
              if (notesCtrl.text.trim().isNotEmpty)
                'notes': notesCtrl.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save Revenue'),
        ),
      ),
    );
  }

  Future<void> _showSettingsSheet() async {
    final TextEditingController compCtrl = TextEditingController(
        text: '${widget.settings['company_name'] ?? 'Your Company'}');
    final TextEditingController marginCtrl = TextEditingController(
        text: '${widget.settings['target_margin_pct'] ?? 12}');
    final TextEditingController paperDaysCtrl = TextEditingController(
        text: '${widget.settings['papers_due_within_days'] ?? 30}');
    final TextEditingController svcKmCtrl = TextEditingController(
        text: '${widget.settings['service_due_within_km'] ?? 1000}');
    final TextEditingController tyrePctCtrl = TextEditingController(
        text: '${widget.settings['tyre_change_alert_pct'] ?? 90}');
    final TextEditingController cf1LabelCtrl = TextEditingController(
        text: '${widget.settings['custom_field_1_label'] ?? 'Custom Field 1'}');
    final TextEditingController cf2LabelCtrl = TextEditingController(
        text: '${widget.settings['custom_field_2_label'] ?? 'Custom Field 2'}');
    final TextEditingController podDaysCtrl = TextEditingController(
        text: '${widget.settings['pod_chase_after_days'] ?? 7}');
    final TextEditingController recentDaysCtrl = TextEditingController(
        text: '${widget.settings['recent_window_days'] ?? 30}');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Profit & Alert Settings',
        fields: <Widget>[
          TextField(
              controller: compCtrl,
              decoration: sheetDec('Company Name (for PDFs & WA)')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: marginCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Target Margin (%)')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: paperDaysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Paper Alert (days)')),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: svcKmCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Service Alert (km)')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: tyrePctCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Tyre Change at (% life)')),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: podDaysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('POD Chase (days)')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: recentDaysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Dashboard Window (days)')),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: cf1LabelCtrl,
                    decoration: sheetDec('Custom Field 1 Heading')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: cf2LabelCtrl,
                    decoration: sheetDec('Custom Field 2 Heading')),
              ),
            ],
          ),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            await widget.repo.saveSettings(<String, dynamic>{
              ...widget.settings,
              'company_name': compCtrl.text.trim(),
              'target_margin_pct': num.tryParse(marginCtrl.text) ?? 12,
              'papers_due_within_days':
                  int.tryParse(paperDaysCtrl.text) ?? 30,
              'service_due_within_km': int.tryParse(svcKmCtrl.text) ?? 1000,
              'tyre_change_alert_pct': int.tryParse(tyrePctCtrl.text) ?? 90,
              'pod_chase_after_days': int.tryParse(podDaysCtrl.text) ?? 7,
              'recent_window_days': int.tryParse(recentDaysCtrl.text) ?? 30,
              'custom_field_1_label': cf1LabelCtrl.text.trim(),
              'custom_field_2_label': cf2LabelCtrl.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save Settings'),
        ),
      ),
    );
  }
}

class _ChartLegendDot extends StatelessWidget {
  const _ChartLegendDot({required this.color, required this.label});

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
