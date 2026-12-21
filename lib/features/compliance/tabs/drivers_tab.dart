import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../data/repositories/compliance_repository.dart';
import '../widgets/compliance_shared.dart';

/// Module 3: Driver Dashboard, Drivers, Attendance, Advances, Salary.
class DriversTab extends StatefulWidget {
  const DriversTab({
    required this.repo,
    required this.lists,
    required this.driverDash,
    required this.drivers,
    required this.attendance,
    required this.advances,
    required this.salaries,
    required this.onRefresh,
    super.key,
  });

  final ComplianceRepository repo;
  final Map<String, dynamic> lists;
  final Map<String, dynamic> driverDash;
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> attendance;
  final List<Map<String, dynamic>> advances;
  final List<Map<String, dynamic>> salaries;
  final Future<void> Function() onRefresh;

  @override
  State<DriversTab> createState() => _DriversTabState();
}

class _DriversTabState extends State<DriversTab> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        buildSubChipRow(
          labels: const <String>[
            'Driver Dashboard',
            'Drivers',
            'Attendance',
            'Advances',
            'Salary',
          ],
          selectedIndex: _subTab,
          onSelected: (int i) => setState(() => _subTab = i),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: switch (_subTab) {
              0 => _buildDashboard(),
              1 => _buildDrivers(),
              2 => _buildAttendance(),
              3 => _buildAdvances(),
              _ => _buildSalary(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final Map<String, dynamic> dash = widget.driverDash;
    final Map<String, dynamic> k =
        (dash['kpis'] as Map?)?.cast<String, dynamic>() ?? dash;
    final List<dynamic> insights = (dash['insights'] as List?) ?? <dynamic>[];
    final List<dynamic> dailySeries =
        (dash['dailySeries'] as List?) ?? <dynamic>[];
    final List<dynamic> todayBreakdown =
        (dash['todayBreakdown'] as List?) ?? <dynamic>[];
    final List<dynamic> advanceByDriver =
        (dash['advanceByDriver'] as List?) ?? <dynamic>[];
    final List<dynamic> licenceRenewals =
        (dash['licenceRenewals'] as List?) ?? <dynamic>[];
    final List<dynamic> days7 = (dash['days7'] as List?) ?? <dynamic>[];
    final List<dynamic> dutyCalendar =
        (dash['dutyCalendar'] as List?) ?? <dynamic>[];

    double maxDaily = 1;
    for (final dynamic d in dailySeries) {
      final Map<dynamic, dynamic> m = d as Map<dynamic, dynamic>;
      final double sum =
          (num.tryParse('${m['on_trip'] ?? 0}') ?? 0).toDouble() +
              (num.tryParse('${m['standby'] ?? 0}') ?? 0).toDouble() +
              (num.tryParse('${m['leave_absent'] ?? 0}') ?? 0).toDouble();
      if (sum > maxDaily) maxDaily = sum;
    }

    double maxAdv = 1;
    for (final dynamic a in advanceByDriver) {
      final double b =
          (num.tryParse('${(a as Map)['balance'] ?? 0}') ?? 0).toDouble();
      if (b > maxAdv) maxAdv = b;
    }

    const List<Color> pieColors = <Color>[
      Color(0xFF10B981),
      Color(0xFF2563EB),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF64748B),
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
            buildKpiCard(
              'Active Crew',
              '${k['total_crew'] ?? widget.drivers.length}',
              Colors.blueGrey.shade800,
            ),
            buildKpiCard(
              'On Trip Today',
              '${k['on_trip_today'] ?? 0}',
              Colors.green.shade700,
            ),
            buildKpiCard(
              'Leave / Absent Today',
              '${k['leave_absent_today'] ?? 0}',
              Colors.orange.shade800,
            ),
            buildKpiCard(
              'Licences Due',
              '${k['licence_due_count'] ?? 0}',
              Colors.red.shade700,
            ),
            buildKpiCard(
              'Advance Balance',
              fmtInr(k['total_advance_balance'] ?? 0),
              Colors.blue.shade700,
            ),
            buildKpiCard(
              'This Month Payroll (${k['unpaid_salaries_count'] ?? 0} to pay)',
              fmtInr(k['monthly_payroll_total'] ?? 0),
              Colors.indigo.shade700,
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
        // 7-Day Attendance Trend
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
              const Text('7-Day Attendance Trend',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (dailySeries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No attendance data yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 165,
                  child: BarChart(
                    BarChartData(
                      maxY: maxDaily + 1,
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
                            reservedSize: 28,
                            interval: 1,
                            getTitlesWidget: (double v, TitleMeta m) => Text(
                              '${v.toInt()}',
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
                              if (i < 0 || i >= dailySeries.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${(dailySeries[i] as Map)['day'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 9.5, color: Color(0xFF475569)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List<BarChartGroupData>.generate(
                        dailySeries.length,
                        (int i) {
                          final Map<dynamic, dynamic> row =
                              dailySeries[i] as Map<dynamic, dynamic>;
                          final double onTrip =
                              (num.tryParse('${row['on_trip'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double standby =
                              (num.tryParse('${row['standby'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double leaveAbs =
                              (num.tryParse('${row['leave_absent'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double total = onTrip + standby + leaveAbs;
                          return BarChartGroupData(
                            x: i,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: total,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                                rodStackItems: <BarChartRodStackItem>[
                                  BarChartRodStackItem(
                                      0, onTrip, const Color(0xFF10B981)),
                                  BarChartRodStackItem(onTrip, onTrip + standby,
                                      const Color(0xFF2563EB)),
                                  BarChartRodStackItem(onTrip + standby, total,
                                      const Color(0xFFF59E0B)),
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
                  spacing: 12,
                  children: <Widget>[
                    _DriverLegendDot(
                        color: Color(0xFF10B981), label: 'On trip'),
                    _DriverLegendDot(
                        color: Color(0xFF2563EB), label: 'Standby'),
                    _DriverLegendDot(
                        color: Color(0xFFF59E0B), label: 'Leave/Absent'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Today's Status Breakdown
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
              const Text("Today's Status Breakdown",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (todayBreakdown.every((dynamic d) =>
                  (num.tryParse('${(d as Map)['value'] ?? 0}') ?? 0) <= 0))
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No crew added yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 155,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 32,
                      sectionsSpace: 2,
                      sections: List<PieChartSectionData>.generate(
                        todayBreakdown.length,
                        (int idx) {
                          final Map<dynamic, dynamic> item =
                              todayBreakdown[idx] as Map<dynamic, dynamic>;
                          final double val =
                              (num.tryParse('${item['value'] ?? 0}') ?? 0)
                                  .toDouble();
                          if (val <= 0) {
                            return PieChartSectionData(
                                value: 0.0001, showTitle: false, radius: 0);
                          }
                          return PieChartSectionData(
                            value: val,
                            color: pieColors[idx % pieColors.length],
                            radius: 42,
                            title: '${val.toInt()}',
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
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: List<Widget>.generate(todayBreakdown.length, (int i) {
                    final Map<dynamic, dynamic> item =
                        todayBreakdown[i] as Map<dynamic, dynamic>;
                    return _DriverLegendDot(
                      color: pieColors[i % pieColors.length],
                      label: '${item['name'] ?? ''} (${item['value'] ?? 0})',
                    );
                  }),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Advance Balance by Driver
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
              const Text('Advance Balance by Driver',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (advanceByDriver.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text('No outstanding advances',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else
                ...advanceByDriver.map((dynamic a) {
                  final Map<dynamic, dynamic> item = a as Map<dynamic, dynamic>;
                  final double bal =
                      (num.tryParse('${item['balance'] ?? 0}') ?? 0).toDouble();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text('${item['name'] ?? ''}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600)),
                            Text(fmtInr(bal),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (bal / maxAdv).clamp(0.0, 1.0),
                            minHeight: 8,
                            backgroundColor: const Color(0xFFF1F5F9),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF2563EB)),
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
        // Licence Renewals (Soonest First)
        const Text('Licence Renewals (Soonest First)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (licenceRenewals.isEmpty)
          buildEmptyCard(Icons.badge_outlined, 'No licence dates recorded',
              'Add licence expiry dates when adding drivers.')
        else
          ...licenceRenewals.map((dynamic d) {
            final Map<dynamic, dynamic> item = d as Map<dynamic, dynamic>;
            final String st = '${item['licence_status'] ?? 'Valid'}';
            final bool expired = st.toLowerCase().contains('expired');
            final bool soon = st.toLowerCase().contains('soon');
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                    '${item['driver_code'] ?? ''} · ${item['name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    'Licence: ${item['licence_no'] ?? '—'} · Valid till: ${'${item['licence_valid_till'] ?? ''}'.split('T').first}'),
                trailing: Text(
                  '${item['days_to_expiry'] ?? 0}d',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: expired
                        ? const Color(0xFFBE123C)
                        : soon
                            ? const Color(0xFFB45309)
                            : const Color(0xFF047857),
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 14),
        // 7-Day Crew Duty Calendar
        const Text('7-Day Crew Duty Calendar',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (dutyCalendar.isEmpty)
          buildEmptyCard(Icons.calendar_view_week_outlined, 'No active crew',
              'Crew duty calendar appears once drivers are added.')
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
                columnSpacing: 12,
                headingRowHeight: 36,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 40,
                columns: <DataColumn>[
                  const DataColumn(label: Text('Crew')),
                  ...days7.map((dynamic day) {
                    final String s = '$day';
                    return DataColumn(
                        label: Text(s.length >= 5 ? s.substring(5) : s));
                  }),
                ],
                rows: dutyCalendar.map((dynamic r) {
                  final Map<dynamic, dynamic> row = r as Map<dynamic, dynamic>;
                  final Map<dynamic, dynamic> cells =
                      (row['cells'] as Map?) ?? <dynamic, dynamic>{};
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text(
                        '${row['driver_code'] ?? ''} · ${row['name'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      )),
                      ...days7.map((dynamic day) {
                        final String st = '${cells[day] ?? '—'}';
                        final String short = switch (st) {
                          'On trip' => 'Trip',
                          'Standby / Yard' => 'Yard',
                          'Leave' => 'Leave',
                          'Absent' => 'Abs',
                          _ => st,
                        };
                        return DataCell(Text(short,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: st == 'On trip'
                                  ? const Color(0xFF047857)
                                  : st == 'Standby / Yard'
                                      ? const Color(0xFF1D4ED8)
                                      : st == 'Leave'
                                          ? const Color(0xFFB45309)
                                          : st == 'Absent'
                                              ? const Color(0xFFBE123C)
                                              : const Color(0xFF94A3B8),
                            )));
                      }),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDrivers() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Drivers & Crew (${widget.drivers.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () async {
                    final List<Map<String, String>> rows =
                        await pickAndParseCsv();
                    if (rows.isEmpty || !mounted) return;
                    int ok = 0;
                    for (final Map<String, String> r in rows) {
                      final String name =
                          (r['name'] ?? r['driver_name'] ?? '').trim();
                      if (name.isEmpty) continue;
                      await widget.repo.addDriver(<String, dynamic>{
                        'name': name,
                        'role': r['role'] ?? 'Driver',
                        'phone': r['phone'] ?? '',
                        'monthly_salary':
                            num.tryParse(r['monthly_salary'] ?? '0') ?? 0,
                        'bhatta_per_day':
                            num.tryParse(r['daily_bhatta'] ?? '0') ?? 0,
                      });
                      ok++;
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Imported $ok drivers')),
                      );
                    }
                    await widget.onRefresh();
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Import'),
                ),
                const SizedBox(width: 6),
                FilledButton.tonalIcon(
                  onPressed: _showAddDriverSheet,
                  icon: const Icon(Icons.person_add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.drivers.isEmpty)
          buildEmptyCard(Icons.badge_outlined, 'No drivers added yet',
              'Add drivers & helpers to track attendance, advances & salary.')
        else
          ...widget.drivers.map(
            (Map<String, dynamic> d) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${d['name']} (${d['role'] ?? 'Driver'})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    '${d['phone'] ?? 'No phone'} · Salary ${fmtInr(d['monthly_salary'])}/mo'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAttendance() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Attendance (${widget.attendance.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: () {
                if (widget.drivers.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Please add a Driver first in Drivers.')),
                  );
                  return;
                }
                _showMarkAttendanceSheet();
              },
              icon: const Icon(Icons.how_to_reg_rounded, size: 18),
              label: const Text('Mark'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.attendance.isEmpty)
          buildEmptyCard(Icons.event_available_outlined, 'No attendance marked',
              'Mark Present, On Trip, or Leave for drivers.')
        else
          ...widget.attendance.take(25).map((Map<String, dynamic> a) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${a['driver_name'] ?? ''} · ${a['status']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(fmtDate(a['work_date'])),
                  trailing: Text(fmtInr(a['bhatta_amount'] ?? 0)),
                ),
              )),
      ],
    );
  }

  Widget _buildAdvances() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Advances (${widget.advances.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: () {
                if (widget.drivers.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Please add a Driver first in Drivers.')),
                  );
                  return;
                }
                _showAddAdvanceSheet();
              },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Give Advance'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.advances.isEmpty)
          buildEmptyCard(Icons.payments_outlined, 'No advances given',
              'Record driver cash/UPI advances to deduct in monthly salary.')
        else
          ...widget.advances.take(25).map((Map<String, dynamic> adv) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${adv['driver_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(fmtDate(adv['advance_date'])),
                  trailing: Text(fmtInr(adv['amount']),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              )),
      ],
    );
  }

  Widget _buildSalary() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Text('Monthly Salaries (${widget.salaries.length})',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (widget.salaries.isEmpty)
          buildEmptyCard(Icons.account_balance_wallet_outlined,
              'No salary settlements yet', 'Monthly salary summaries appear here.')
        else
          ...widget.salaries.take(25).map((Map<String, dynamic> s) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${s['driver_name'] ?? ''} · ${s['salary_month']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      'Base ${fmtInr(s['base_salary'])} - Adv ${fmtInr(s['advances_deducted'])}'),
                  trailing: Text(fmtInr(s['net_payable']),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              )),
      ],
    );
  }

  Future<void> _showAddDriverSheet() async {
    final List<String> roles = getListOptions(
      widget.lists,
      'crew_roles',
      const <String>['Driver', 'Helper', 'Driver cum helper'],
    );
    String role = roles.first;
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final TextEditingController salCtrl = TextEditingController();
    final TextEditingController bhattaCtrl = TextEditingController();
    final TextEditingController licCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Add Driver / Crew',
          fields: <Widget>[
            TextField(
                controller: nameCtrl, decoration: sheetDec('Driver Name *')),
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: role,
                    decoration: sheetDec('Role'),
                    items: roles
                        .map((String r) =>
                            DropdownMenuItem<String>(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (String? v) => setModal(() => role = v ?? role),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: sheetDec('Phone')),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: salCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Salary / Mo (₹)')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: bhattaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Daily Bhatta (₹)')),
                ),
              ],
            ),
            TextField(
                controller: licCtrl, decoration: sheetDec('DL Number')),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await widget.repo.addDriver(<String, dynamic>{
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'monthly_salary': num.tryParse(salCtrl.text) ?? 0,
                'bhatta_per_day': num.tryParse(bhattaCtrl.text) ?? 0,
                if (licCtrl.text.trim().isNotEmpty)
                  'license_number': licCtrl.text.trim(),
                'role': role,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Driver'),
          ),
        ),
      ),
    );
  }

  Future<void> _showMarkAttendanceSheet() async {
    dynamic driverId = widget.drivers.first['id'];
    String status = 'Present';
    final TextEditingController bhattaCtrl = TextEditingController(text: '0');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Mark Driver Attendance',
          fields: <Widget>[
            DropdownButtonFormField<dynamic>(
              isExpanded: true,
              value: driverId,
              decoration: sheetDec('Driver *'),
              items: widget.drivers
                  .map((Map<String, dynamic> d) => DropdownMenuItem<dynamic>(
                        value: d['id'],
                        child: Text('${d['name']}'),
                      ))
                  .toList(),
              onChanged: (dynamic v) => setModal(() => driverId = v),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: status,
              decoration: sheetDec('Status'),
              items: const <String>['Present', 'On Trip', 'Leave', 'Absent']
                  .map((String s) =>
                      DropdownMenuItem<String>(value: s, child: Text(s)))
                  .toList(),
              onChanged: (String? v) => setModal(() => status = v ?? status),
            ),
            TextField(
                controller: bhattaCtrl,
                keyboardType: TextInputType.number,
                decoration: sheetDec('Bhatta (₹)')),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.saveAttendance(<String, dynamic>{
                'driver_id': driverId,
                'work_date': DateTime.now().toIso8601String().substring(0, 10),
                'status': status,
                'bhatta_amount': num.tryParse(bhattaCtrl.text) ?? 0,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Attendance'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddAdvanceSheet() async {
    dynamic driverId = widget.drivers.first['id'];
    final List<String> payModes = getListOptions(
      widget.lists,
      'driver_payment_modes',
      const <String>['Cash', 'UPI', 'Bank transfer', 'Salary cut'],
    );
    String mode = payModes.first;
    final TextEditingController amtCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Give Driver Advance',
          fields: <Widget>[
            DropdownButtonFormField<dynamic>(
              isExpanded: true,
              value: driverId,
              decoration: sheetDec('Driver *'),
              items: widget.drivers
                  .map((Map<String, dynamic> d) => DropdownMenuItem<dynamic>(
                        value: d['id'],
                        child: Text('${d['name']}'),
                      ))
                  .toList(),
              onChanged: (dynamic v) => setModal(() => driverId = v),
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
                    items: payModes
                        .map((String m) =>
                            DropdownMenuItem<String>(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (String? v) => setModal(() => mode = v ?? mode),
                  ),
                ),
              ],
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addAdvance(<String, dynamic>{
                'driver_id': driverId,
                'advance_date':
                    DateTime.now().toIso8601String().substring(0, 10),
                'amount': num.tryParse(amtCtrl.text) ?? 0,
                'payment_mode': mode,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Advance'),
          ),
        ),
      ),
    );
  }
}

class _DriverLegendDot extends StatelessWidget {
  const _DriverLegendDot({required this.color, required this.label});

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
