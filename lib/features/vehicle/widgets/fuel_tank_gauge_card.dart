import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../data/models/vehicle.dart';

/// Displays semi-circular fuel gauge(s) for a fuel-enabled vehicle.
/// Renders 1 gauge for single-tank vehicles and 2 side-by-side gauges
/// for dual-tank vehicles, matching the web dashboard gauge design.
class FuelTankGaugeCard extends StatelessWidget {
  const FuelTankGaugeCard({required this.vehicle, super.key});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final List<TankReading> tanks = vehicle.tankReadings;
    if (tanks.isEmpty) return const SizedBox.shrink();

    final double? mileage = vehicle.effectiveMileage;
    final bool isMulti = tanks.length >= 2;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: isMulti
          ? Row(
              children: <Widget>[
                Expanded(
                  child: _SingleTankGauge(
                    tank: tanks[0],
                    mileage: mileage,
                    showTankIndex: true,
                  ),
                ),
                Container(
                  width: 1,
                  height: 132,
                  color: const Color(0x5994A3B8),
                ),
                Expanded(
                  child: _SingleTankGauge(
                    tank: tanks[1],
                    mileage: mileage,
                    showTankIndex: true,
                  ),
                ),
              ],
            )
          : _SingleTankGauge(
              tank: tanks[0],
              mileage: mileage,
              showTankIndex: false,
            ),
    );
  }
}

class _SingleTankGauge extends StatelessWidget {
  const _SingleTankGauge({
    required this.tank,
    required this.mileage,
    required this.showTankIndex,
  });

  final TankReading tank;
  final double? mileage;
  final bool showTankIndex;

  @override
  Widget build(BuildContext context) {
    final String capText = tank.capacity > 0 ? '${tank.capacity.round()} Ltr' : '--';
    final String header = showTankIndex ? '${tank.name} Size - $capText' : 'Tank Size - $capText';
    final String litresStr = tank.litres % 1 == 0
        ? tank.litres.round().toString()
        : tank.litres.toStringAsFixed(1);
    final String centerLabel = showTankIndex ? '${tank.name} - $litresStr Ltr' : '$litresStr Ltr';
    final double progress = (tank.percentage / 100.0).clamp(0.0, 1.0);
    final Color fillColor = tank.percentage < 15 ? const Color(0xFFEF4444) : const Color(0xFF84CC16);
    final String? rangeText = mileage != null && mileage! > 0
        ? '${(tank.litres * mileage!).toStringAsFixed(1)} Km'
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          header,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 150,
          height: 84,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: <Widget>[
              CustomPaint(
                size: const Size(150, 84),
                painter: _SemiCircleGaugePainter(
                  progress: progress,
                  fillColor: fillColor,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  centerLabel,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _MetricColumn(label: 'Level', value: '${tank.percentage}%'),
            if (rangeText != null) ...<Widget>[
              const SizedBox(width: 14),
              _MetricColumn(label: 'Range', value: rangeText),
            ],
          ],
        ),
      ],
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

class _SemiCircleGaugePainter extends CustomPainter {
  const _SemiCircleGaugePainter({
    required this.progress,
    required this.fillColor,
  });

  final double progress;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height - 6);
    final double outerRadius = (size.width / 2) - 4;
    final double trackRadius = outerRadius - 10;
    const double strokeWidth = 12;

    // Outer thin border arc + baseline
    final Paint borderPaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      math.pi,
      math.pi,
      false,
      borderPaint,
    );
    canvas.drawLine(
      Offset(center.dx - outerRadius, center.dy),
      Offset(center.dx + outerRadius, center.dy),
      borderPaint,
    );

    // Background track arc
    final Paint trackPaint = Paint()
      ..color = const Color(0xBFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: trackRadius),
      math.pi,
      math.pi,
      false,
      trackPaint,
    );

    // Filled progress arc
    if (progress > 0) {
      final Paint fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackRadius),
        math.pi,
        math.pi * progress,
        false,
        fillPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SemiCircleGaugePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.fillColor != fillColor;
  }
}
