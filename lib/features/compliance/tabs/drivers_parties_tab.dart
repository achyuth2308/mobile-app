import 'package:flutter/material.dart';

import '../../../data/repositories/compliance_repository.dart';
import '../widgets/compliance_shared.dart';

/// Module 3 (Drivers, Attendance, Advances, Salary) + Module 4 (Party Ledger, Ageing, Bills, Receipts).
class DriversPartiesTab extends StatefulWidget {
  const DriversPartiesTab({
    required this.repo,
    required this.drivers,
    required this.attendance,
    required this.advances,
    required this.salaries,
    required this.partyDash,
    required this.parties,
    required this.bills,
    required this.receipts,
    required this.onRefresh,
    super.key,
  });

  final ComplianceRepository repo;
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> attendance;
  final List<Map<String, dynamic>> advances;
  final List<Map<String, dynamic>> salaries;
  final Map<String, dynamic> partyDash;
  final List<Map<String, dynamic>> parties;
  final List<Map<String, dynamic>> bills;
  final List<Map<String, dynamic>> receipts;
  final Future<void> Function() onRefresh;

  @override
  State<DriversPartiesTab> createState() => _DriversPartiesTabState();
}

class _DriversPartiesTabState extends State<DriversPartiesTab> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        buildSubChipRow(
          labels: const <String>[
            'Parties & Ageing',
            'Bills & Receipts',
            'Drivers',
            'Attendance & Salary',
          ],
          selectedIndex: _subTab,
          onSelected: (int i) => setState(() => _subTab = i),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: switch (_subTab) {
              0 => _buildParties(),
              1 => _buildBillsReceipts(),
              2 => _buildDrivers(),
              _ => _buildAttendanceSalary(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildParties() {
    final Map<String, dynamic> pkpis =
        (widget.partyDash['kpis'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{};

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          children: <Widget>[
            buildKpiCard('Total Billed', fmtInr(pkpis['total_billed']),
                Colors.indigo.shade700),
            buildKpiCard('Outstanding', fmtInr(pkpis['outstanding']),
                Colors.red.shade700),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Parties (${widget.parties.length})',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            FilledButton.tonalIcon(
              onPressed: _showAddPartySheet,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Party'),
            ),
          ],
        ),
        const SizedBox(height: 6),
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

  Widget _buildBillsReceipts() {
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
                      content: Text('Please add a Party first in Parties & Ageing.'),
                    ),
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
        const SizedBox(height: 6),
        if (widget.bills.isEmpty)
          buildEmptyCard(Icons.receipt_long_outlined, 'No freight bills yet',
              'Create GST/TDS freight bills against your parties.')
        else
          ...widget.bills.take(20).map((Map<String, dynamic> b) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${b['bill_no'] ?? ''} · ${b['party_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${'${b['bill_date']}'.substring(0, 10)} · ${b['status'] ?? ''}'),
                  trailing: Text(fmtInr(b['total_amount']),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              )),
        const SizedBox(height: 12),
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
                      content: Text('Please add a Party first in Parties & Ageing.'),
                    ),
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
        const SizedBox(height: 6),
        if (widget.receipts.isEmpty)
          buildEmptyCard(Icons.payments_outlined, 'No receipts recorded',
              'Record UPI, Cash, or Bank receipts with TDS.')
        else
          ...widget.receipts.take(20).map((Map<String, dynamic> r) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${r['party_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${'${r['receipt_date']}'.substring(0, 10)} · ${r['payment_mode'] ?? ''}'),
                  trailing: Text(fmtInr(r['amount']),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.green.shade700)),
                ),
              )),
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
            FilledButton.tonalIcon(
              onPressed: _showAddDriverSheet,
              icon: const Icon(Icons.person_add_rounded, size: 18),
              label: const Text('Add Driver'),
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

  Widget _buildAttendanceSalary() {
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
                      content: Text('Please add a Driver first in the Drivers tab.'),
                    ),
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
        const SizedBox(height: 6),
        if (widget.attendance.isEmpty)
          buildEmptyCard(Icons.event_available_outlined, 'No attendance marked',
              'Mark Present, On Trip, or Leave for drivers.')
        else
          ...widget.attendance.take(15).map((Map<String, dynamic> a) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${a['driver_name'] ?? ''} · ${a['status']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${'${a['work_date']}'.substring(0, 10)}'),
                  trailing: Text(fmtInr(a['bhatta_amount'] ?? 0)),
                ),
              )),
        const SizedBox(height: 12),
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
                      content: Text('Please add a Driver first in the Drivers tab.'),
                    ),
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
        const SizedBox(height: 6),
        ...widget.advances.take(10).map((Map<String, dynamic> adv) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${adv['driver_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${'${adv['advance_date']}'.substring(0, 10)}'),
                trailing: Text(fmtInr(adv['amount']),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            )),
        const SizedBox(height: 12),
        Text('Monthly Salaries (${widget.salaries.length})',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (widget.salaries.isEmpty)
          buildEmptyCard(Icons.account_balance_wallet_outlined,
              'No salary settlements yet', 'Monthly salary summaries appear here.')
        else
          ...widget.salaries.take(15).map((Map<String, dynamic> s) => Card(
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
    final TextEditingController gstCtrl = TextEditingController(text: '0');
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

  Future<void> _showAddDriverSheet() async {
    String role = 'Driver';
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
                    items: const <String>[
                      'Driver',
                      'Helper',
                      'Driver cum helper',
                    ]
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
            TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: sheetDec('Amount (₹) *')),
          ],
          submitButton: FilledButton(
            onPressed: () async {
              await widget.repo.addAdvance(<String, dynamic>{
                'driver_id': driverId,
                'advance_date':
                    DateTime.now().toIso8601String().substring(0, 10),
                'amount': num.tryParse(amtCtrl.text) ?? 0,
                'payment_mode': 'Cash',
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
