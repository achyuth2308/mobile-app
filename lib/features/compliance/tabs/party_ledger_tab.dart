import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../data/repositories/compliance_repository.dart';
import '../widgets/compliance_shared.dart';

/// Module 4: Ledger Dashboard, Parties, Bills, Receipts, Lists & Settings.
class PartyLedgerTab extends StatefulWidget {
  const PartyLedgerTab({
    required this.repo,
    required this.partyDash,
    required this.parties,
    required this.bills,
    required this.receipts,
    required this.ledgerSettings,
    required this.onRefresh,
    super.key,
  });

  final ComplianceRepository repo;
  final Map<String, dynamic> partyDash;
  final List<Map<String, dynamic>> parties;
  final List<Map<String, dynamic>> bills;
  final List<Map<String, dynamic>> receipts;
  final Map<String, dynamic> ledgerSettings;
  final Future<void> Function() onRefresh;

  @override
  State<PartyLedgerTab> createState() => _PartyLedgerTabState();
}

class _PartyLedgerTabState extends State<PartyLedgerTab> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        buildSubChipRow(
          labels: const <String>[
            'Ledger Dashboard',
            'Parties',
            'Bills',
            'Receipts',
            'Lists & Settings',
          ],
          selectedIndex: _subTab,
          onSelected: (int i) => setState(() => _subTab = i),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: switch (_subTab) {
              0 => _buildDashboard(),
              1 => _buildParties(),
              2 => _buildBills(),
              3 => _buildReceipts(),
              _ => _buildLedgerSettings(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final Map<String, dynamic> dash = widget.partyDash;
    final Map<String, dynamic> k =
        (dash['kpis'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};
    final List<dynamic> insights = (dash['insights'] as List?) ?? <dynamic>[];
    final List<dynamic> billedVsRec =
        (dash['billed_vs_received'] as List?) ?? <dynamic>[];
    final List<dynamic> outByAge =
        (dash['outstanding_by_age'] as List?) ?? <dynamic>[];
    final List<dynamic> biggest =
        (dash['biggest_balances'] as List?) ?? <dynamic>[];
    final List<dynamic> byMode =
        (dash['received_by_mode'] as List?) ?? <dynamic>[];

    double maxBilledRec = 1;
    for (final dynamic m in billedVsRec) {
      final Map<dynamic, dynamic> row = m as Map<dynamic, dynamic>;
      final double b = (num.tryParse('${row['billed'] ?? 0}') ?? 0).toDouble();
      final double r =
          (num.tryParse('${row['received'] ?? 0}') ?? 0).toDouble();
      if (b > maxBilledRec) maxBilledRec = b;
      if (r > maxBilledRec) maxBilledRec = r;
    }

    const List<Color> pieColors = <Color>[
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF7C3AED),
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
                'Billed', fmtInr(k['total_billed']), Colors.indigo.shade700),
            buildKpiCard('Received + TDS', fmtInr(k['total_received']),
                Colors.green.shade700),
            buildKpiCard(
                'Outstanding', fmtInr(k['outstanding']), Colors.red.shade700),
            buildKpiCard('Due in 7d', fmtInr(k['due_soon'] ?? 0),
                Colors.orange.shade800),
            buildKpiCard(
                'Over 30d', fmtInr(k['over_30'] ?? 0), Colors.red.shade900),
            buildKpiCard(
                'TDS Cut', fmtInr(k['total_tds'] ?? 0), Colors.purple.shade700),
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
                  'INSIGHTS',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF92400E)),
                ),
                const SizedBox(height: 4),
                ...insights.map((dynamic line) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $line',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF78350F))),
                    )),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Billed vs Received (Last 6 Months)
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
              const Text('Billed vs Received (Last 6 Months)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (billedVsRec.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No billing history yet',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 170,
                  child: BarChart(
                    BarChartData(
                      maxY: maxBilledRec * 1.15,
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
                              if (i < 0 || i >= billedVsRec.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${(billedVsRec[i] as Map)['month_label'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 9.5, color: Color(0xFF475569)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List<BarChartGroupData>.generate(
                        billedVsRec.length,
                        (int i) {
                          final Map<dynamic, dynamic> row =
                              billedVsRec[i] as Map<dynamic, dynamic>;
                          final double billed =
                              (num.tryParse('${row['billed'] ?? 0}') ?? 0)
                                  .toDouble();
                          final double rec =
                              (num.tryParse('${row['received'] ?? 0}') ?? 0)
                                  .toDouble();
                          return BarChartGroupData(
                            x: i,
                            barsSpace: 4,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: billed,
                                width: 10,
                                color: const Color(0xFF4F46E5),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(3)),
                              ),
                              BarChartRodData(
                                toY: rec,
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
                    _LedgerLegendDot(color: Color(0xFF4F46E5), label: 'Billed'),
                    _LedgerLegendDot(
                        color: Color(0xFF10B981), label: 'Received + TDS'),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Outstanding by Age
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
              const Text('Outstanding by Age',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (outByAge.every((dynamic d) =>
                  (num.tryParse('${(d as Map)['amount'] ?? 0}') ?? 0) <= 0))
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text('No outstanding balances',
                        style: TextStyle(color: Colors.black45)),
                  ),
                )
              else ...<Widget>[
                SizedBox(
                  height: 155,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 28,
                      sectionsSpace: 2,
                      sections: List<PieChartSectionData>.generate(
                        outByAge.length,
                        (int idx) {
                          final Map<dynamic, dynamic> item =
                              outByAge[idx] as Map<dynamic, dynamic>;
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
                            radius: 44,
                            title: '${item['bucket'] ?? ''}',
                            titleStyle: const TextStyle(
                                fontSize: 10,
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
                  children: List<Widget>.generate(outByAge.length, (int i) {
                    final Map<dynamic, dynamic> item =
                        outByAge[i] as Map<dynamic, dynamic>;
                    return _LedgerLegendDot(
                      color: pieColors[i % pieColors.length],
                      label:
                          '${item['bucket'] ?? ''}: ${fmtInr(item['amount'])}',
                    );
                  }),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Biggest Balances (Top 8)
        const Text('Biggest Balances (Top 8)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (biggest.isEmpty)
          buildEmptyCard(Icons.account_balance_wallet_outlined,
              'No outstanding balances', 'Top party balances appear here.')
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: biggest.map((dynamic b) {
                final Map<dynamic, dynamic> item = b as Map<dynamic, dynamic>;
                return ListTile(
                  dense: true,
                  title: Text(
                      '${item['party_code'] ?? ''} · ${item['name'] ?? ''}',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                  trailing: Text(fmtInr(item['balance']),
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4338CA))),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 14),
        // Received by Mode
        const Text('Received by Mode',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (byMode.isEmpty)
          buildEmptyCard(Icons.payments_outlined, 'No receipts recorded',
              'Receipt totals by payment mode appear here.')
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
                columnSpacing: 20,
                headingRowHeight: 36,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 40,
                columns: const <DataColumn>[
                  DataColumn(label: Text('Mode')),
                  DataColumn(label: Text('Receipts'), numeric: true),
                  DataColumn(label: Text('Total Credited'), numeric: true),
                ],
                rows: byMode.map((dynamic m) {
                  final Map<dynamic, dynamic> row = m as Map<dynamic, dynamic>;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(Text('${row['mode'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text('${row['count'] ?? 0}')),
                      DataCell(Text(fmtInr(row['total']),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF047857)))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildParties() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Parties (${widget.parties.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: widget.parties.isEmpty
                      ? null
                      : () => exportCsvAndShare(
                            context: context,
                            filename: 'party-ageing.csv',
                            headers: const <String>[
                              'Code',
                              'Party',
                              'City',
                              'Phone',
                              'Billed',
                              'Received+TDS',
                              'Balance',
                              '0-30d',
                              '31-60d',
                              '61-90d',
                              '90+d',
                            ],
                            rows: widget.parties
                                .map((Map<String, dynamic> p) => <dynamic>[
                                      p['party_code'] ?? '',
                                      p['party_name'] ?? '',
                                      p['city'] ?? '',
                                      p['phone'] ?? '',
                                      p['billed'] ?? 0,
                                      p['received_tds'] ?? 0,
                                      p['balance'] ?? 0,
                                      p['age_0_30'] ?? 0,
                                      p['age_31_60'] ?? 0,
                                      p['age_61_90'] ?? 0,
                                      p['age_over_90'] ?? 0,
                                    ])
                                .toList(),
                          ),
                  icon: const Icon(Icons.download_rounded, size: 15),
                  label: const Text('CSV'),
                ),
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  onPressed: () async {
                    final List<Map<String, String>> rows =
                        await pickAndParseCsv();
                    if (rows.isEmpty || !mounted) return;
                    int ok = 0;
                    for (final Map<String, String> r in rows) {
                      final String name =
                          (r['party_name'] ?? r['name'] ?? '').trim();
                      if (name.isEmpty) continue;
                      await widget.repo.addParty(<String, dynamic>{
                        'party_name': name,
                        'city': r['city'] ?? '',
                        'phone': r['phone'] ?? '',
                        'gstin': r['gstin'] ?? '',
                        'credit_days':
                            int.tryParse(r['credit_days'] ?? '30') ?? 30,
                        'opening_balance':
                            num.tryParse(r['opening_balance'] ?? '0') ?? 0,
                      });
                      ok++;
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Imported $ok parties')),
                      );
                    }
                    await widget.onRefresh();
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 15),
                  label: const Text('Import'),
                ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  onPressed: _showAddPartySheet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.parties.isEmpty)
          buildEmptyCard(Icons.business_outlined, 'No parties added yet',
              'Add transport customers to issue GST bills & track ageing.')
        else
          ...widget.parties.map((Map<String, dynamic> p) {
            final num bal = num.tryParse('${p['balance'] ?? 0}') ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('${p['party_name']}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Billed ${fmtInr(p['billed'])} · Bal ${fmtInr(bal)}\n0-30d: ${fmtInr(p['age_0_30'])} · 31-60d: ${fmtInr(p['age_31_60'])} · 60+d: ${fmtInr((num.tryParse('${p['age_61_90'] ?? 0}') ?? 0) + (num.tryParse('${p['age_over_90'] ?? 0}') ?? 0))}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                isThreeLine: true,
                trailing: bal > 0
                    ? IconButton(
                        icon:
                            const Icon(Icons.chat_rounded, color: Colors.green),
                        tooltip: 'WhatsApp Payment Reminder',
                        onPressed: () => launchWhatsApp(
                          context,
                          p['phone']?.toString(),
                          'Hello ${p['party_name']},\nPayment reminder: Outstanding balance is ${fmtInr(bal)}. Please share payment status.',
                        ),
                      )
                    : const Icon(Icons.check_circle, color: Colors.green),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildBills() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Freight Bills (${widget.bills.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: () {
                if (widget.parties.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Please add a Party first in Parties.')),
                  );
                  return;
                }
                _showAddBillSheet();
              },
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              label: const Text('New Bill'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.bills.isEmpty)
          buildEmptyCard(Icons.receipt_long_outlined, 'No freight bills yet',
              'Create GST/TDS freight bills against your parties.')
        else
          ...widget.bills.take(25).map((Map<String, dynamic> b) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${b['bill_no'] ?? ''} · ${b['party_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${fmtDate(b['bill_date'])} · ${b['status'] ?? ''}'),
                  trailing: Text(fmtInr(b['total_amount']),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              )),
      ],
    );
  }

  Widget _buildReceipts() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Receipts (${widget.receipts.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: () {
                if (widget.parties.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Please add a Party first in Parties.')),
                  );
                  return;
                }
                _showAddReceiptSheet();
              },
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Record Receipt'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.receipts.isEmpty)
          buildEmptyCard(Icons.payments_outlined, 'No receipts recorded',
              'Record UPI, Cash, or Bank receipts with TDS.')
        else
          ...widget.receipts.take(25).map((Map<String, dynamic> r) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${r['party_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${fmtDate(r['receipt_date'])} · ${r['payment_mode'] ?? ''}'),
                  trailing: Text(fmtInr(r['amount']),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.green.shade700)),
                ),
              )),
      ],
    );
  }

  Widget _buildLedgerSettings() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        Card(
          child: ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Billing & GST/TDS Settings',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              'Company: ${widget.ledgerSettings['company_name'] ?? 'Your Company'}\nBill Prefix: ${widget.ledgerSettings['invoice_prefix'] ?? 'INV-'} · Default GST: ${widget.ledgerSettings['default_gst_pct'] ?? 0}% · Credit: ${widget.ledgerSettings['default_credit_days'] ?? 30}d',
            ),
            isThreeLine: true,
            trailing: FilledButton.tonal(
              onPressed: _showLedgerSettingsSheet,
              child: const Text('Edit'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddPartySheet() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController phoneCtrl = TextEditingController();
    final TextEditingController cityCtrl = TextEditingController();
    final TextEditingController gstinCtrl = TextEditingController();
    final TextEditingController creditCtrl = TextEditingController(text: '30');
    final TextEditingController openCtrl = TextEditingController(text: '0');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Add Party',
        fields: <Widget>[
          TextField(
              controller: nameCtrl, decoration: sheetDec('Party Name *')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: sheetDec('Phone')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: cityCtrl, decoration: sheetDec('City')),
              ),
            ],
          ),
          TextField(controller: gstinCtrl, decoration: sheetDec('GSTIN')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: creditCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Credit Days')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: openCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Opening Bal (₹)')),
              ),
            ],
          ),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            if (nameCtrl.text.trim().isEmpty) return;
            await widget.repo.addParty(<String, dynamic>{
              'party_name': nameCtrl.text.trim(),
              'phone': phoneCtrl.text.trim(),
              'city': cityCtrl.text.trim(),
              if (gstinCtrl.text.trim().isNotEmpty)
                'gstin': gstinCtrl.text.trim(),
              'credit_days': int.tryParse(creditCtrl.text) ?? 30,
              'opening_balance': num.tryParse(openCtrl.text) ?? 0,
            });
            if (ctx.mounted) Navigator.pop(ctx);
            await widget.onRefresh();
          },
          child: const Text('Save Party'),
        ),
      ),
    );
  }

  Future<void> _showAddBillSheet() async {
    dynamic partyId = widget.parties.first['id'];
    final TextEditingController lrCtrl = TextEditingController();
    final TextEditingController baseCtrl = TextEditingController();
    final TextEditingController gstCtrl = TextEditingController(
        text: '${widget.ledgerSettings['default_gst_pct'] ?? 0}');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'New Freight Bill',
          fields: <Widget>[
            DropdownButtonFormField<dynamic>(
              isExpanded: true,
              value: partyId,
              decoration: sheetDec('Party *'),
              items: widget.parties
                  .map((Map<String, dynamic> p) => DropdownMenuItem<dynamic>(
                        value: p['id'],
                        child: Text('${p['party_name']}'),
                      ))
                  .toList(),
              onChanged: (dynamic v) => setModal(() => partyId = v),
            ),
            TextField(
                controller: lrCtrl,
                decoration: sheetDec('LR / Trip Ref (optional)')),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: baseCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Freight (₹) *')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: gstCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('GST (%)')),
                ),
              ],
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addBill(<String, dynamic>{
                'party_id': partyId,
                'bill_date': DateTime.now().toIso8601String().substring(0, 10),
                if (lrCtrl.text.trim().isNotEmpty)
                  'lr_number': lrCtrl.text.trim(),
                'base_amount': num.tryParse(baseCtrl.text) ?? 0,
                'gst_pct': num.tryParse(gstCtrl.text) ?? 0,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Bill'),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddReceiptSheet() async {
    dynamic partyId = widget.parties.first['id'];
    final TextEditingController amtCtrl = TextEditingController();
    final TextEditingController tdsCtrl = TextEditingController(text: '0');
    String mode = 'UPI';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setModal) => buildSheetBody(
          ctx: ctx,
          title: 'Record Party Receipt',
          fields: <Widget>[
            DropdownButtonFormField<dynamic>(
              isExpanded: true,
              value: partyId,
              decoration: sheetDec('Party *'),
              items: widget.parties
                  .map((Map<String, dynamic> p) => DropdownMenuItem<dynamic>(
                        value: p['id'],
                        child: Text('${p['party_name']}'),
                      ))
                  .toList(),
              onChanged: (dynamic v) => setModal(() => partyId = v),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                      controller: amtCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('Received (₹) *')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                      controller: tdsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: sheetDec('TDS Cut (₹)')),
                ),
              ],
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: mode,
              decoration: sheetDec('Mode'),
              items: const <String>['Cash', 'UPI', 'NEFT/RTGS', 'Cheque']
                  .map((String m) =>
                      DropdownMenuItem<String>(value: m, child: Text(m)))
                  .toList(),
              onChanged: (String? v) => setModal(() => mode = v ?? mode),
            ),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addReceipt(<String, dynamic>{
                'party_id': partyId,
                'receipt_date':
                    DateTime.now().toIso8601String().substring(0, 10),
                'amount': num.tryParse(amtCtrl.text) ?? 0,
                'tds_amount': num.tryParse(tdsCtrl.text) ?? 0,
                'payment_mode': mode,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              await widget.onRefresh();
            },
            child: const Text('Save Receipt'),
          ),
        ),
      ),
    );
  }

  Future<void> _showLedgerSettingsSheet() async {
    final TextEditingController compCtrl = TextEditingController(
        text: '${widget.ledgerSettings['company_name'] ?? 'Your Company'}');
    final TextEditingController prefixCtrl = TextEditingController(
        text: '${widget.ledgerSettings['invoice_prefix'] ?? 'INV-'}');
    final TextEditingController gstCtrl = TextEditingController(
        text: '${widget.ledgerSettings['default_gst_pct'] ?? 0}');
    final TextEditingController creditCtrl = TextEditingController(
        text: '${widget.ledgerSettings['default_credit_days'] ?? 30}');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => buildSheetBody(
        ctx: ctx,
        title: 'Party Ledger Settings',
        fields: <Widget>[
          TextField(
              controller: compCtrl, decoration: sheetDec('Company Name')),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                    controller: prefixCtrl,
                    decoration: sheetDec('Bill Prefix')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: gstCtrl,
                    keyboardType: TextInputType.number,
                    decoration: sheetDec('Default GST (%)')),
              ),
            ],
          ),
          TextField(
              controller: creditCtrl,
              keyboardType: TextInputType.number,
              decoration: sheetDec('Default Credit Days')),
        ],
        submitButton: FilledButton(
          onPressed: () async {
            await widget.repo.saveLedgerSettings(<String, dynamic>{
              ...widget.ledgerSettings,
              'company_name': compCtrl.text.trim(),
              'invoice_prefix': prefixCtrl.text.trim(),
              'default_gst_pct': num.tryParse(gstCtrl.text) ?? 0,
              'default_credit_days': int.tryParse(creditCtrl.text) ?? 30,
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

class _LedgerLegendDot extends StatelessWidget {
  const _LedgerLegendDot({required this.color, required this.label});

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
