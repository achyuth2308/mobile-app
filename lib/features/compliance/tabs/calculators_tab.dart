import 'package:flutter/material.dart';

import '../widgets/compliance_shared.dart';

/// Module 5: Trip Cost & Freight Quote, Load & Route, Per-Km & Break-Even, and Loan EMI.
class MobileCalculatorsTab extends StatefulWidget {
  const MobileCalculatorsTab({super.key});

  @override
  State<MobileCalculatorsTab> createState() => _MobileCalculatorsTabState();
}

class _MobileCalculatorsTabState extends State<MobileCalculatorsTab> {
  // Trip Quote
  final TextEditingController _distCtrl = TextEditingController(text: '500');
  final TextEditingController _kmplCtrl = TextEditingController(text: '4.0');
  final TextEditingController _dieselRateCtrl =
      TextEditingController(text: '92');
  final TextEditingController _tollCtrl = TextEditingController(text: '2500');
  final TextEditingController _bhattaCtrl = TextEditingController(text: '1500');
  final TextEditingController _marginCtrl = TextEditingController(text: '15');

  // Load & Route
  final TextEditingController _loadTonnesCtrl =
      TextEditingController(text: '18');
  final TextEditingController _capTonnesCtrl =
      TextEditingController(text: '21');
  final TextEditingController _avgSpeedCtrl = TextEditingController(text: '42');

  // Break-Even
  final TextEditingController _monthlyFixedCtrl =
      TextEditingController(text: '75000');
  final TextEditingController _contribPerTripCtrl =
      TextEditingController(text: '12500');

  // EMI
  final TextEditingController _loanCtrl =
      TextEditingController(text: '1800000');
  final TextEditingController _roiCtrl = TextEditingController(text: '9.5');
  final TextEditingController _monthsCtrl = TextEditingController(text: '48');

  @override
  void dispose() {
    _distCtrl.dispose();
    _kmplCtrl.dispose();
    _dieselRateCtrl.dispose();
    _tollCtrl.dispose();
    _bhattaCtrl.dispose();
    _marginCtrl.dispose();
    _loadTonnesCtrl.dispose();
    _capTonnesCtrl.dispose();
    _avgSpeedCtrl.dispose();
    _monthlyFixedCtrl.dispose();
    _contribPerTripCtrl.dispose();
    _loanCtrl.dispose();
    _roiCtrl.dispose();
    _monthsCtrl.dispose();
    super.dispose();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final double dist = double.tryParse(_distCtrl.text) ?? 0;
    final double kmpl = double.tryParse(_kmplCtrl.text) ?? 4.0;
    final double rate = double.tryParse(_dieselRateCtrl.text) ?? 92;
    final double toll = double.tryParse(_tollCtrl.text) ?? 0;
    final double bhatta = double.tryParse(_bhattaCtrl.text) ?? 0;
    final double marginPct = double.tryParse(_marginCtrl.text) ?? 15;

    final double fuelCost = kmpl > 0 ? (dist / kmpl) * rate : 0;
    final double tripCost = fuelCost + toll + bhatta;
    final double quote = tripCost * (1 + marginPct / 100);
    final double perKm = dist > 0 ? tripCost / dist : 0;

    final double loadT = double.tryParse(_loadTonnesCtrl.text) ?? 0;
    final double capT = double.tryParse(_capTonnesCtrl.text) ?? 21;
    final double speed = double.tryParse(_avgSpeedCtrl.text) ?? 42;
    final double utilPct = capT > 0 ? (loadT / capT) * 100 : 0;
    final double transitHrs = speed > 0 ? dist / speed : 0;

    final double fixedMo = double.tryParse(_monthlyFixedCtrl.text) ?? 0;
    final double contrib = double.tryParse(_contribPerTripCtrl.text) ?? 0;
    final int breakEvenTrips = contrib > 0 ? (fixedMo / contrib).ceil() : 0;

    final double loan = double.tryParse(_loanCtrl.text) ?? 0;
    final double annualRoi = double.tryParse(_roiCtrl.text) ?? 0;
    final int n = int.tryParse(_monthsCtrl.text) ?? 0;
    double emi = 0;
    if (loan > 0 && n > 0) {
      final double r = annualRoi / 12 / 100;
      if (r == 0) {
        emi = loan / n;
      } else {
        double powVal = 1;
        for (int i = 0; i < n; i++) {
          powVal *= (1 + r);
        }
        emi = (loan * r * powVal) / (powVal - 1);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        _card(
          title: '1. Trip Cost & Freight Quote',
          child: Column(
            children: <Widget>[
              _row2(
                TextField(
                  controller: _distCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Distance (km)'),
                ),
                TextField(
                  controller: _kmplCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Mileage (km/L)'),
                ),
              ),
              const SizedBox(height: 10),
              _row2(
                TextField(
                  controller: _dieselRateCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Diesel (₹/L)'),
                ),
                TextField(
                  controller: _tollCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Toll (₹)'),
                ),
              ),
              const SizedBox(height: 10),
              _row2(
                TextField(
                  controller: _bhattaCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Bhatta (₹)'),
                ),
                TextField(
                  controller: _marginCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Margin (%)'),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Trip Cost: ${fmtInr(tripCost)}  ·  ₹${perKm.toStringAsFixed(1)}/km',
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Suggested Quote: ${fmtInr(quote)}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF34D399),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: '2. Load & Route Planner',
          child: Column(
            children: <Widget>[
              _row2(
                TextField(
                  controller: _loadTonnesCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Load (Tonnes)'),
                ),
                TextField(
                  controller: _capTonnesCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Capacity (Tonnes)'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _avgSpeedCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: _dec('Avg Speed (km/h)'),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Capacity Used: ${utilPct.toStringAsFixed(0)}%  ·  Est. Driving: ${transitHrs.toStringAsFixed(1)} hrs',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: '3. Break-Even Trips per Month',
          child: Column(
            children: <Widget>[
              _row2(
                TextField(
                  controller: _monthlyFixedCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Monthly Fixed (₹)'),
                ),
                TextField(
                  controller: _contribPerTripCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Profit / Trip (₹)'),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Break-Even: $breakEvenTrips trips / month',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: '4. Truck Loan EMI Calculator',
          child: Column(
            children: <Widget>[
              TextField(
                controller: _loanCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: _dec('Loan Amount (₹)'),
              ),
              const SizedBox(height: 10),
              _row2(
                TextField(
                  controller: _roiCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Interest (% p.a.)'),
                ),
                TextField(
                  controller: _monthsCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: _dec('Months'),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Estimated Monthly EMI: ${fmtInr(emi)}/mo',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6D28D9),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _row2(Widget a, Widget b) {
    return Row(
      children: <Widget>[
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
      ],
    );
  }
}
