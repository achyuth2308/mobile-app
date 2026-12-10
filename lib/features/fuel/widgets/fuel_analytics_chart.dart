import 'dart:math';
import 'dart:ui' as ui;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../models/fuel_telemetry_point.dart';

/// Horizontally scrollable & two-finger pinch-zoomable Fuel & Speed Chart:
/// - Fixed Left Y-Axis: Fuel level (Ltrs)
/// - Fixed Right Y-Axis: Speed (km/h) (when Speed series is active)
/// - Two-finger pinch-to-zoom (1.0x to 6.0x) and 1-finger horizontal pan/scrub
/// - Vehicle Activity Ribbon at bottom: 🟢 Moving, 🟧 Idle, ⚪ Parked
/// - Interactive Event Badges for Refuels (⛽ +XX L) and Drains (⚠️ -XX L)
/// - Modern translucent area fill gradient (eliminates heavy solid block)
/// - Clean formatted tooltip with fuel percentage and human-readable odometer
class FuelAnalyticsChart extends StatefulWidget {
  const FuelAnalyticsChart({
    required this.points,
    this.startDate,
    this.endDate,
    this.height = 260.0,
    this.showFilteredFuel = true,
    this.showSpeed = false,
    this.showEngine = false,
    this.showAllFuel = false,
    this.showNormalize = false,
    this.refuelEvents = const <Map<String, dynamic>>[],
    this.theftEvents = const <Map<String, dynamic>>[],
    this.tankCapacity = 300.0,
    super.key,
  });

  final List<FuelTelemetryPoint> points;
  final DateTime? startDate;
  final DateTime? endDate;
  final double height;
  final bool showFilteredFuel;
  final bool showSpeed;
  final bool showEngine;
  final bool showAllFuel;
  final bool showNormalize;
  final List<Map<String, dynamic>> refuelEvents;
  final List<Map<String, dynamic>> theftEvents;
  final double tankCapacity;

  @override
  State<FuelAnalyticsChart> createState() => _FuelAnalyticsChartState();
}

class _ChartEventMarker {
  final int pointIndex;
  final bool isRefuel;
  final double liters;
  final DateTime timestamp;
  final double fuelLevel;
  final String? address;

  _ChartEventMarker({
    required this.pointIndex,
    required this.isRefuel,
    required this.liters,
    required this.timestamp,
    required this.fuelLevel,
    this.address,
  });
}

class _FuelAnalyticsChartState extends State<FuelAnalyticsChart> {
  int? _selectedPointIdx;
  final ScrollController _scrollController = ScrollController();

  // Multi-touch tracking for 2-finger horizontal zoom & 1-finger horizontal pan/scrub
  double _scale = 1.0;
  double _baseContentWidth = 1400.0;
  final Map<int, Offset> _activePointers = <int, Offset>{};
  double _initialPinchDistance = 0.0;
  double _pinchInitialScale = 1.0;
  double _lastPanX = 0.0;
  double _lastPanY = 0.0;
  bool _isPinching = false;
  bool _isHorizontalPanning = false;

  @override
  void didUpdateWidget(covariant FuelAnalyticsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points != oldWidget.points) {
      _selectedPointIdx = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _applyZoom(double targetScale, double? focalViewportX) {
    if ((targetScale - _scale).abs() < 0.005) return;
    final double oldScale = _scale;
    final double focalX = focalViewportX ?? 160.0;
    final double currentOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final double currentWidth = _baseContentWidth * oldScale;
    final double contentPoint = currentOffset + focalX;
    final double fraction = (contentPoint / currentWidth).clamp(0.0, 1.0);

    setState(() {
      _scale = targetScale;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final double newWidth = _baseContentWidth * _scale;
        final double newOffset = (fraction * newWidth) - focalX;
        final double maxOffset = _scrollController.position.maxScrollExtent;
        _scrollController.jumpTo(newOffset.clamp(0.0, max(0.0, maxOffset)));
      }
    });
  }

  void _onPointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.localPosition;
    if (_activePointers.length == 1) {
      _lastPanX = event.localPosition.dx;
      _lastPanY = event.localPosition.dy;
      _isPinching = false;
      _isHorizontalPanning = false;
    } else if (_activePointers.length == 2) {
      _isPinching = true;
      _isHorizontalPanning = false;
      final List<Offset> pts = _activePointers.values.toList();
      _initialPinchDistance = (pts[0].dx - pts[1].dx).abs();
      _pinchInitialScale = _scale;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    _activePointers[event.pointer] = event.localPosition;
    if (_activePointers.length >= 2) {
      _isPinching = true;
      final List<Offset> pts = _activePointers.values.toList();
      final double currentDistance = (pts[0].dx - pts[1].dx).abs();
      final double focalX = (pts[0].dx + pts[1].dx) / 2;
      if (_initialPinchDistance > 12.0) {
        final double ratio = currentDistance / _initialPinchDistance;
        final double targetScale = (_pinchInitialScale * ratio).clamp(1.0, 6.0);
        _applyZoom(targetScale, focalX);
      }
    } else if (_activePointers.length == 1 && !_isPinching) {
      final double deltaX = event.localPosition.dx - _lastPanX;
      final double deltaY = event.localPosition.dy - _lastPanY;

      if (!_isHorizontalPanning) {
        if (deltaX.abs() > 4.0 && deltaX.abs() > deltaY.abs() * 1.2) {
          _isHorizontalPanning = true;
        }
      }

      if (_isHorizontalPanning && _scrollController.hasClients) {
        _lastPanX = event.localPosition.dx;
        _lastPanY = event.localPosition.dy;
        final double maxScroll = _scrollController.position.maxScrollExtent;
        final double target =
            (_scrollController.offset - deltaX).clamp(0.0, maxScroll);
        _scrollController.jumpTo(target);
      }
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      _isPinching = false;
      _isHorizontalPanning = false;
    } else if (_activePointers.length == 1) {
      _lastPanX = _activePointers.values.first.dx;
      _lastPanY = _activePointers.values.first.dy;
      _isHorizontalPanning = false;
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.isEmpty) {
      _isPinching = false;
      _isHorizontalPanning = false;
    }
  }

  static Widget _emptyTitleWidget(double value, TitleMeta meta) =>
      const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.show_chart_rounded,
                size: 38, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(
              'No fuel telemetry data for this period',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 0. Establish true clock-time axis (hours from midnight of start day)
        final DateTime rawStart = widget.startDate ?? widget.points.first.timestamp;
        final DateTime origin =
            DateTime(rawStart.year, rawStart.month, rawStart.day, 0, 0, 0);
        final DateTime rawEnd = widget.endDate ?? widget.points.last.timestamp;

        double hourFromOrigin(DateTime t) =>
            (t.difference(origin).inSeconds / 3600.0).clamp(0.0, 24.0 * 366);

        final double firstPtHour = hourFromOrigin(widget.points.first.timestamp);
        final double lastPtHour = hourFromOrigin(widget.points.last.timestamp);
        final double rawStartHour = hourFromOrigin(rawStart);
        final double rawEndHour = hourFromOrigin(rawEnd);

        final double minHour =
            min(firstPtHour.floorToDouble(), rawStartHour.floorToDouble());
        final double rawMaxHour = max(lastPtHour, rawEndHour);
        final double maxHour = max(
          minHour + 1.0,
          rawMaxHour.ceilToDouble(),
        );
        final double spanHours = max(1.0, maxHour - minHour);

        // 1. Time-bucket sampling so dense driving & sparse parked intervals preserve true clock scale
        final List<FuelTelemetryPoint> displayPoints;
        if (widget.points.length > 220) {
          const int targetBuckets = 180;
          final Map<int, FuelTelemetryPoint> bucketBest =
              <int, FuelTelemetryPoint>{};
          for (final FuelTelemetryPoint cand in widget.points) {
            final double h = hourFromOrigin(cand.timestamp);
            final int b = (((h - minHour) / spanHours) * targetBuckets)
                .floor()
                .clamp(0, targetBuckets - 1);
            final FuelTelemetryPoint? existing = bucketBest[b];
            if (existing == null ||
                cand.speed > existing.speed ||
                (cand.ignition && !existing.ignition && existing.speed <= 0)) {
              bucketBest[b] = cand;
            }
          }
          final List<int> sortedKeys = bucketBest.keys.toList()..sort();
          final List<FuelTelemetryPoint> sampled = <FuelTelemetryPoint>[
            widget.points.first,
            for (final int k in sortedKeys)
              if (bucketBest[k] != widget.points.first &&
                  bucketBest[k] != widget.points.last)
                bucketBest[k]!,
          ];
          if (sampled.last != widget.points.last) {
            sampled.add(widget.points.last);
          }
          displayPoints = sampled;
        } else {
          displayPoints = widget.points;
        }

        // Compute monotonic clock-hour X coordinates and normalized fractions (0..1)
        final List<double> displayHours = <double>[];
        final List<double> displayFractions = <double>[];
        double prevHour = minHour;
        for (int i = 0; i < displayPoints.length; i++) {
          double h = hourFromOrigin(displayPoints[i].timestamp)
              .clamp(minHour, maxHour);
          if (h < prevHour) h = prevHour;
          prevHour = h;
          displayHours.add(h);
          displayFractions.add(((h - minHour) / spanHours).clamp(0.0, 1.0));
        }

        double xFractionForTime(DateTime t) {
          final double h = hourFromOrigin(t).clamp(minHour, maxHour);
          return ((h - minHour) / spanHours).clamp(0.0, 1.0);
        }

        int nearestPointIndexForTapX(double tapX, double totalWidth) {
          final double targetFrac = (tapX / totalWidth).clamp(0.0, 1.0);
          final double targetHour = minHour + (targetFrac * spanHours);
          int best = 0;
          double minDiff = double.infinity;
          for (int i = 0; i < displayHours.length; i++) {
            final double diff = (displayHours[i] - targetHour).abs();
            if (diff < minDiff) {
              minDiff = diff;
              best = i;
            }
          }
          return best;
        }

    // 2. Find first valid fuel reading to forward-fill overnight parked periods
    double firstValidFuel = 0.0;
    for (final FuelTelemetryPoint pt in displayPoints) {
      final double val = pt.filteredFuel > 0 ? pt.filteredFuel : pt.displayFuel;
      if (val > 0) {
        firstValidFuel = val;
        break;
      }
    }

    // 3. Compute min & max bounds across active series
    double minFuel = double.infinity;
    double maxFuel = -double.infinity;
    double maxSpeed = 0.0;

    for (final FuelTelemetryPoint p in displayPoints) {
      final double f = p.filteredFuel > 0 ? p.filteredFuel : p.displayFuel;
      if (f > 0) {
        minFuel = min(minFuel, f);
        maxFuel = max(maxFuel, f);
      }
      maxSpeed = max(maxSpeed, p.speed);
    }

    if (minFuel == double.infinity) {
      minFuel = 0.0;
      maxFuel = firstValidFuel > 0 ? firstValidFuel + 20 : 100.0;
    }

    // Left Y-Axis (Fuel): scale from 0 to ceil(maxFuel)
    const double plotMinFuel = 0.0;
    final double plotMaxFuel = max(40.0, ((maxFuel + 20) / 25.0).ceil() * 25.0);
    final double fuelInterval = max(1.0, (plotMaxFuel - plotMinFuel) / 4);

    // Right Y-Axis (Speed): 0 to 100 km/h (or higher if vehicle drove faster)
    final double plotMaxSpeed =
        max(100.0, ((maxSpeed + 15) / 25.0).ceil() * 25.0);

    // Build spots for each series
    final List<FlSpot> filteredFuelSpots = <FlSpot>[];
    final List<FlSpot> speedSpots = <FlSpot>[];
    final List<FlSpot> engineSpots = <FlSpot>[];

    final double engineOnY = plotMinFuel + (0.12 * (plotMaxFuel - plotMinFuel));
    final double engineOffY = plotMinFuel + (0.012 * (plotMaxFuel - plotMinFuel));
    final double speedZeroY = plotMinFuel + (0.008 * (plotMaxFuel - plotMinFuel));
    double lastKnownFuel = firstValidFuel;

    for (int i = 0; i < displayPoints.length; i++) {
      final FuelTelemetryPoint pt = displayPoints[i];
      final double x = displayHours[i];

      // Fuel (Smooth Area) - forward filled so overnight parking stays flat at startFuel
      if (widget.showFilteredFuel) {
        double fVal = pt.filteredFuel > 0 ? pt.filteredFuel : pt.displayFuel;
        if (fVal <= 0.0 && lastKnownFuel > 0.0) {
          fVal = lastKnownFuel;
        } else if (fVal > 0.0) {
          lastKnownFuel = fVal;
        }
        filteredFuelSpots.add(FlSpot(x, fVal.clamp(plotMinFuel, plotMaxFuel)));
      }

      // Speed (Orange line mapped to Right Y-Axis scale)
      if (widget.showSpeed) {
        final double speedFraction = (pt.speed / plotMaxSpeed).clamp(0.0, 1.0);
        final double speedY = pt.speed <= 0
            ? speedZeroY
            : plotMinFuel + (speedFraction * (plotMaxFuel - plotMinFuel));
        speedSpots.add(FlSpot(x, speedY));
      }

      // Engine Ignition (Yellow step line: elevated clearly when ON, slightly above 0 axis when OFF)
      if (widget.showEngine) {
        final double eY = pt.ignition ? engineOnY : engineOffY;
        engineSpots.add(FlSpot(x, eY));
      }
    }

    final double axisWidths = 26.0 + (widget.showSpeed ? 32.0 : 0.0);
    final double availableWidth = max(240.0, constraints.maxWidth - axisWidths);
    final bool isMultiDay = spanHours > 24.0;
    final double bottomReservedSize = isMultiDay ? 40.0 : 26.0;
    // Single-day (<= 24h) reserves 38px/hour for "0:00, 1:00..."; multi-day reserves 168px/day (~7px/hr) for scrollable "dd MMM / HH:00" ticks.
    final double minHourWidth =
        !isMultiDay ? spanHours * 38.0 : (spanHours / 24.0) * 168.0;
    _baseContentWidth = max(availableWidth, minHourWidth);
    final double chartContentWidth = _baseContentWidth * _scale;
    final double pxPerHour = chartContentWidth / spanHours;
    int hourStep = 1;
    if (isMultiDay) {
      for (final int candidate in <int>[1, 2, 3, 4, 6, 12, 24]) {
        if (pxPerHour * candidate >= 56.0) {
          hourStep = candidate;
          break;
        }
        hourStep = 24;
      }
    }
    final double timeInterval = hourStep.toDouble();
    final double plotAreaHeight = widget.height - (bottomReservedSize + 2.0);

    // Detect refuel & theft event markers for the chart
    final List<_ChartEventMarker> eventMarkers = <_ChartEventMarker>[];

    for (final Map<String, dynamic> refuel in widget.refuelEvents) {
      final double liters = (refuel['liters'] as num?)?.toDouble() ?? 0.0;
      if (liters < 5.0) continue;
      final DateTime? refTime = refuel['timestamp'] as DateTime? ??
          (refuel['endTime'] as DateTime?);
      int bestIdx = 0;
      if (refTime != null) {
        int minDiffMs = 999999999;
        for (int i = 0; i < displayPoints.length; i++) {
          final int diff =
              (displayPoints[i].timestamp.difference(refTime).inMilliseconds)
                  .abs();
          if (diff < minDiffMs) {
            minDiffMs = diff;
            bestIdx = i;
          }
        }
      }
      final double fLevel = displayPoints[bestIdx].displayFuel;
      eventMarkers.add(_ChartEventMarker(
        pointIndex: bestIdx,
        isRefuel: true,
        liters: liters,
        timestamp: displayPoints[bestIdx].timestamp,
        fuelLevel: fLevel > 0 ? fLevel : lastKnownFuel,
        address: refuel['address'] as String?,
      ));
    }

    for (final Map<String, dynamic> theft in widget.theftEvents) {
      final double liters = (theft['liters'] as num?)?.toDouble() ?? 0.0;
      if (liters < 3.0) continue;
      final DateTime? thTime = theft['timestamp'] as DateTime? ??
          (theft['endTime'] as DateTime?);
      int bestIdx = 0;
      if (thTime != null) {
        int minDiffMs = 999999999;
        for (int i = 0; i < displayPoints.length; i++) {
          final int diff =
              (displayPoints[i].timestamp.difference(thTime).inMilliseconds)
                  .abs();
          if (diff < minDiffMs) {
            minDiffMs = diff;
            bestIdx = i;
          }
        }
      }
      final double fLevel = displayPoints[bestIdx].displayFuel;
      eventMarkers.add(_ChartEventMarker(
        pointIndex: bestIdx,
        isRefuel: false,
        liters: liters,
        timestamp: displayPoints[bestIdx].timestamp,
        fuelLevel: fLevel > 0 ? fLevel : lastKnownFuel,
        address: theft['address'] as String?,
      ));
    }

    // Auto-fallback: if backend events list was empty, detect significant visual jumps
    if (eventMarkers.isEmpty && displayPoints.length >= 2) {
      for (int i = 1; i < displayPoints.length; i++) {
        final double prevF = displayPoints[i - 1].displayFuel;
        final double currF = displayPoints[i].displayFuel;
        if (prevF <= 0 || currF <= 0) continue;

        if (currF - prevF >= 9.0) {
          eventMarkers.add(_ChartEventMarker(
            pointIndex: i,
            isRefuel: true,
            liters: (currF - prevF * 10).round() / 10.0,
            timestamp: displayPoints[i].timestamp,
            fuelLevel: currF,
          ));
        } else if (prevF - currF >= 6.0 &&
            !displayPoints[i].ignition &&
            displayPoints[i].speed <= 2.0) {
          eventMarkers.add(_ChartEventMarker(
            pointIndex: i,
            isRefuel: false,
            liters: (prevF - currF * 10).round() / 10.0,
            timestamp: displayPoints[i].timestamp,
            fuelLevel: currF,
          ));
        }
      }
    }

    // Construct the chart bars (draw Fuel area in the back, then Engine, then Speed on top)
    final List<LineChartBarData> bars = <LineChartBarData>[];

    if (widget.showFilteredFuel && filteredFuelSpots.isNotEmpty) {
      bars.add(
        LineChartBarData(
          spots: filteredFuelSpots,
          isCurved: true,
          curveSmoothness: 0.14,
          preventCurveOverShooting: true,
          color: const Color(0xFF0284C7), // Clean Sky/Navy Blue
          barWidth: 2.2,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF38BDF8).withOpacity(0.65),
                const Color(0xFF0284C7).withOpacity(0.18),
              ],
            ),
          ),
        ),
      );
    }

    if (widget.showEngine && engineSpots.isNotEmpty) {
      bars.add(
        LineChartBarData(
          spots: engineSpots,
          isCurved: false,
          color: const Color(0xFFEAB308), // Sun Yellow
          barWidth: 2.6,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: const Color(0xFFFACC15).withValues(alpha: 0.16),
          ),
        ),
      );
    }

    if (widget.showSpeed && speedSpots.isNotEmpty) {
      bars.add(
        LineChartBarData(
          spots: speedSpots,
          isCurved: false,
          color: const Color(0xFFEA580C), // Vibrant Orange
          barWidth: 2.2,
          dotData: const FlDotData(show: false),
        ),
      );
    }

    // Compute spot coordinates for the selected point (SpeechBubbleTooltip)
    double? spotX;
    double? spotY;
    FuelTelemetryPoint? selectedPt;
    double? selectedFuel;

    if (_selectedPointIdx != null &&
        _selectedPointIdx! >= 0 &&
        _selectedPointIdx! < displayPoints.length) {
      selectedPt = displayPoints[_selectedPointIdx!];
      final double rawFuel = selectedPt.filteredFuel > 0
          ? selectedPt.filteredFuel
          : selectedPt.displayFuel;
      selectedFuel = rawFuel > 0 ? rawFuel : lastKnownFuel;

      spotX = displayFractions[_selectedPointIdx!] * chartContentWidth;
      final double fuelFraction =
          ((selectedFuel - plotMinFuel) / (plotMaxFuel - plotMinFuel))
              .clamp(0.0, 1.0);
      spotY = (1.0 - fuelFraction) * plotAreaHeight;
    }

    const double bubbleWidth = 190.0;
    const double bubbleHeight = 120.0;

    double tooltipLeft = 0.0;
    double tooltipTop = 0.0;
    bool arrowPointsDown = true;
    double arrowXFraction = 0.5;

    if (spotX != null && spotY != null) {
      if (spotY < plotAreaHeight * 0.45) {
        arrowPointsDown = false;
        tooltipTop = spotY + 8.0;
      } else {
        arrowPointsDown = true;
        tooltipTop = (spotY - bubbleHeight - 8.0)
            .clamp(2.0, plotAreaHeight - bubbleHeight);
      }

      final double idealLeft = spotX - (bubbleWidth / 2);
      tooltipLeft = idealLeft.clamp(
        4.0,
        max(4.0, chartContentWidth - bubbleWidth - 4.0),
      );
      arrowXFraction = ((spotX - tooltipLeft) / bubbleWidth).clamp(0.12, 0.88);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Fixed Left Y-Axis (Fuel Litres) - Tightened width from 34px to 26px
            SizedBox(
              width: 26,
              height: widget.height,
              child: LineChart(
                LineChartData(
                  minY: plotMinFuel,
                  maxY: plotMaxFuel,
                  minX: 0,
                  maxX: 1,
                  lineTouchData: const LineTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      right: BorderSide(color: Color(0xFF94A3B8), width: 1.2),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: fuelInterval,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Text(
                              '${value.round()}',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF475569),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    rightTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles:
                        const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: bottomReservedSize,
                        getTitlesWidget: _emptyTitleWidget,
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: const [FlSpot(0, 0), FlSpot(1, 0)],
                      color: Colors.transparent,
                      barWidth: 0,
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Horizontally Scrollable & Two-Finger Pinch-Zoomable Graph Canvas
            Expanded(
              child: Listener(
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerUp,
                onPointerCancel: _onPointerCancel,
                onPointerSignal: (PointerSignalEvent event) {
                  if (event is PointerScrollEvent) {
                    // Mouse wheel / trackpad pinch zoom for web and desktop
                    if (event.scrollDelta.dy != 0) {
                      final double zoomFactor =
                          event.scrollDelta.dy < 0 ? 1.15 : 0.87;
                      final double targetScale =
                          (_scale * zoomFactor).clamp(1.0, 6.0);
                      _applyZoom(targetScale, event.localPosition.dx);
                    }
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTap: () => _applyZoom(1.0, null),
                  onTapUp: (TapUpDetails details) {
                    final double tapX = details.localPosition.dx +
                        (_scrollController.hasClients
                            ? _scrollController.offset
                            : 0.0);
                    final int tappedIdx =
                        nearestPointIndexForTapX(tapX, chartContentWidth);
                    setState(() {
                      _selectedPointIdx =
                          (_selectedPointIdx == tappedIdx) ? null : tappedIdx;
                    });
                  },
                  onHorizontalDragUpdate: (DragUpdateDetails details) {
                    // Smooth scrubber drag across timeline
                    final double dragX = details.localPosition.dx +
                        (_scrollController.hasClients
                            ? _scrollController.offset
                            : 0.0);
                    final int scrubbedIdx =
                        nearestPointIndexForTapX(dragX, chartContentWidth);
                    if (_selectedPointIdx != scrubbedIdx) {
                      setState(() {
                        _selectedPointIdx = scrubbedIdx;
                      });
                    }
                  },
                  child: ScrollConfiguration(
                    behavior: const MaterialScrollBehavior().copyWith(
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        width: chartContentWidth,
                        height: widget.height,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Base Chart Lines & Area Fill
                            LineChart(
                              LineChartData(
                                minX: minHour,
                                maxX: maxHour,
                                minY: plotMinFuel,
                                maxY: plotMaxFuel,
                                lineTouchData: const LineTouchData(enabled: false),
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: true,
                                  horizontalInterval: fuelInterval,
                                  verticalInterval: timeInterval,
                                  getDrawingHorizontalLine: (value) => const FlLine(
                                    color: Color(0xFFE2E8F0),
                                    strokeWidth: 0.8,
                                  ),
                                  getDrawingVerticalLine: (value) {
                                    final bool isMidnightLine = isMultiDay &&
                                        (value - value.roundToDouble()).abs() <
                                            0.01 &&
                                        value.round() % 24 == 0;
                                    return FlLine(
                                      color: isMidnightLine
                                          ? const Color(0xFF94A3B8)
                                              .withValues(alpha: 0.6)
                                          : const Color(0xFFE2E8F0),
                                      strokeWidth: isMidnightLine ? 1.1 : 0.8,
                                    );
                                  },
                                ),
                                borderData: FlBorderData(
                                  show: true,
                                  border: Border(
                                    bottom: const BorderSide(
                                        color: Color(0xFF94A3B8), width: 1.2),
                                    top: const BorderSide(
                                        color: Color(0xFFCBD5E1), width: 0.8),
                                    right: widget.showSpeed
                                        ? BorderSide.none
                                        : const BorderSide(
                                            color: Color(0xFF94A3B8), width: 1.2),
                                  ),
                                ),
                                titlesData: FlTitlesData(
                                  leftTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: bottomReservedSize,
                                      interval: timeInterval,
                                      getTitlesWidget:
                                          (double value, TitleMeta meta) {
                                        if ((value - value.roundToDouble())
                                                .abs() >
                                            0.01) {
                                          return const SizedBox.shrink();
                                        }
                                        final int hourTick = value.round();
                                        final bool isAligned =
                                            hourTick % hourStep == 0;
                                        if (hourStep > 1 && !isAligned) {
                                          final bool isStartEdge =
                                              (value - minHour).abs() < 0.05;
                                          final bool isEndEdge =
                                              (maxHour - value).abs() < 0.05;
                                          if (!isStartEdge && !isEndEdge) {
                                            return const SizedBox.shrink();
                                          }
                                          final double distToNeighborHours =
                                              isStartEdge
                                                  ? ((hourTick / hourStep)
                                                              .ceil() *
                                                          hourStep -
                                                      value)
                                                  : (value -
                                                      (hourTick / hourStep)
                                                              .floor() *
                                                          hourStep);
                                          if (distToNeighborHours * pxPerHour <
                                              54.0) {
                                            return const SizedBox.shrink();
                                          }
                                        }

                                        EdgeInsets pad = EdgeInsets.only(
                                            top: isMultiDay ? 4 : 6);
                                        if ((value - minHour).abs() < 0.05) {
                                          pad = EdgeInsets.only(
                                              top: isMultiDay ? 4 : 6,
                                              left: 14);
                                        } else if ((maxHour - value).abs() <
                                            0.05) {
                                          pad = EdgeInsets.only(
                                              top: isMultiDay ? 4 : 6,
                                              right: 14);
                                        }

                                        final Widget labelChild;
                                        if (!isMultiDay) {
                                          labelChild = Text(
                                            '$hourTick:00',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF64748B),
                                              fontWeight: FontWeight.w700,
                                            ),
                                          );
                                        } else {
                                          final DateTime tickDt = origin.add(
                                              Duration(hours: hourTick));
                                          final bool isDayBoundary =
                                              hourTick % 24 == 0;
                                          final String dateStr =
                                              DateFormat('dd MMM')
                                                  .format(tickDt);
                                          final String timeStr =
                                              '${(hourTick % 24).toString().padLeft(2, '0')}:00';
                                          labelChild = Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal:
                                                      isDayBoundary ? 5 : 2,
                                                  vertical:
                                                      isDayBoundary ? 1 : 0,
                                                ),
                                                decoration: isDayBoundary
                                                    ? BoxDecoration(
                                                        color: const Color(
                                                            0xFFE0F2FE),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                      )
                                                    : null,
                                                child: Text(
                                                  dateStr,
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    height: 1.1,
                                                    color: isDayBoundary
                                                        ? const Color(
                                                            0xFF0369A1)
                                                        : const Color(
                                                            0xFF475569),
                                                    fontWeight: isDayBoundary
                                                        ? FontWeight.w800
                                                        : FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                timeStr,
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  height: 1.1,
                                                  color: isDayBoundary
                                                      ? const Color(0xFF0284C7)
                                                      : const Color(0xFF64748B),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          );
                                        }

                                        return SideTitleWidget(
                                          axisSide: meta.axisSide,
                                          space: 2,
                                          child: Padding(
                                            padding: pad,
                                            child: labelChild,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                lineBarsData: bars,
                              ),
                            ),

                          // Vehicle Activity Ribbon (Moving, Idle, Parked) sitting cleanly below the plot baseline
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: bottomReservedSize - 5.0,
                            height: 4,
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _ActivityRibbonPainter(
                                  points: displayPoints,
                                  pointFractions: displayFractions,
                                  chartContentWidth: chartContentWidth,
                                ),
                              ),
                            ),
                          ),

                          // High-Contrast Dots & Value Badges Layer
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _TimelineDotsAndBadgesPainter(
                                  points: displayPoints,
                                  pointFractions: displayFractions,
                                  plotMinFuel: plotMinFuel,
                                  plotMaxFuel: plotMaxFuel,
                                  plotMaxSpeed: plotMaxSpeed,
                                  plotAreaHeight: plotAreaHeight,
                                  chartContentWidth: chartContentWidth,
                                  scale: _scale,
                                  showFuel: widget.showFilteredFuel,
                                  showSpeed: widget.showSpeed,
                                  lastKnownFuel: lastKnownFuel,
                                ),
                              ),
                            ),
                          ),

                          // Refuel & Theft Event Badges Layer
                          for (final _ChartEventMarker marker in eventMarkers) ...[
                            Builder(builder: (context) {
                              final double mx = xFractionForTime(marker.timestamp) *
                                  chartContentWidth;
                              final double fFrac = ((marker.fuelLevel -
                                          plotMinFuel) /
                                      (plotMaxFuel - plotMinFuel))
                                  .clamp(0.0, 1.0);
                              final double my =
                                  (1.0 - fFrac) * plotAreaHeight;

                              return Positioned(
                                left: mx - 28,
                                top: (my - 26).clamp(2.0, plotAreaHeight - 20),
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedPointIdx = marker.pointIndex;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: marker.isRefuel
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFDC2626),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: Colors.white, width: 1.2),
                                      boxShadow: [
                                        BoxShadow(
                                          color: (marker.isRefuel
                                                  ? const Color(0xFF16A34A)
                                                  : const Color(0xFFDC2626))
                                              .withValues(alpha: 0.45),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1.5),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          marker.isRefuel
                                              ? Icons.local_gas_station_rounded
                                              : Icons.warning_amber_rounded,
                                          color: Colors.white,
                                          size: 11,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${marker.isRefuel ? '+' : '-'}${marker.liters.toStringAsFixed(0)}L',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],

                          // Translucent Speech-Bubble Callout & Spot Target Indicators
                          if (spotX != null &&
                              spotY != null &&
                              selectedPt != null &&
                              selectedFuel != null) ...[
                            // 1. Vertical guideline
                            Positioned(
                              left: spotX - 0.75,
                              top: 0,
                              bottom: bottomReservedSize,
                              child: IgnorePointer(
                                child: Container(
                                  width: 1.5,
                                  color: const Color(0xFF0284C7)
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                            ),

                            // 2. Data spot glow circle
                            Positioned(
                              left: spotX - 4.5,
                              top: spotY - 4.5,
                              child: IgnorePointer(
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0284C7)
                                            .withValues(alpha: 0.5),
                                        blurRadius: 4,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // 3. Transparent Speech-Bubble Callout Card
                            Positioned(
                              left: tooltipLeft,
                              top: tooltipTop,
                              width: bubbleWidth,
                              child: IgnorePointer(
                                child: SpeechBubbleTooltip(
                                  point: selectedPt,
                                  fuel: selectedFuel,
                                  tankCapacity: widget.tankCapacity,
                                  arrowPointsDown: arrowPointsDown,
                                  arrowXOffset: arrowXFraction,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3. Fixed Right Y-Axis (Speed km/h) - Pinned outside the scrollable canvas
          if (widget.showSpeed) ...[
              SizedBox(
                width: 32,
                height: widget.height,
                child: LineChart(
                  LineChartData(
                    minY: plotMinFuel,
                    maxY: plotMaxFuel,
                    minX: 0,
                    maxX: 1,
                    lineTouchData: const LineTouchData(enabled: false),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(
                      show: true,
                      border: const Border(
                        left: BorderSide(color: Color(0xFF94A3B8), width: 1.2),
                      ),
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: fuelInterval,
                          getTitlesWidget: (double value, TitleMeta meta) {
                            final double fraction = ((value - plotMinFuel) /
                                    (plotMaxFuel - plotMinFuel))
                                .clamp(0.0, 1.0);
                            final int speedVal =
                                (fraction * plotMaxSpeed).round();
                            return Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Text(
                                '$speedVal',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFEA580C),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: bottomReservedSize,
                          getTitlesWidget: _emptyTitleWidget,
                        ),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: const [FlSpot(0, 0), FlSpot(1, 0)],
                        color: Colors.transparent,
                        barWidth: 0,
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),

        // Activity Ribbon Legend (🟢 Moving, 🟧 Idle, ⚪ Parked)
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 4,
            children: [
              _legendDot(const Color(0xFF16A34A), 'Moving'),
              _legendDot(const Color(0xFFF59E0B), 'Idle (Engine ON)'),
              _legendDot(const Color(0xFF94A3B8), 'Parked (OFF)'),
            ],
          ),
        ),
      ],
    );
      },
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

/// Canvas painter for the continuous vehicle activity status ribbon
class _ActivityRibbonPainter extends CustomPainter {
  const _ActivityRibbonPainter({
    required this.points,
    required this.pointFractions,
    required this.chartContentWidth,
  });

  final List<FuelTelemetryPoint> points;
  final List<double> pointFractions;
  final double chartContentWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || pointFractions.length != points.length) return;
    final int total = points.length;

    final Paint paintMoving = Paint()
      ..color = const Color(0xFF16A34A)
      ..style = PaintingStyle.fill;

    final Paint paintIdle = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.fill;

    final Paint paintParked = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.fill;

    const double barHeight = 4.0;
    final double top = size.height - barHeight;

    for (int i = 0; i < total; i++) {
      final FuelTelemetryPoint pt = points[i];
      final double xStart = (i == 0
              ? pointFractions[0]
              : (pointFractions[i - 1] + pointFractions[i]) * 0.5) *
          chartContentWidth;
      final double xEnd = (i == total - 1
              ? pointFractions[total - 1]
              : (pointFractions[i] + pointFractions[i + 1]) * 0.5) *
          chartContentWidth;

      final Paint p = pt.speed > 6
          ? paintMoving
          : (pt.ignition ? paintIdle : paintParked);

      canvas.drawRect(
        Rect.fromLTRB(xStart, top, max(xStart + 0.5, xEnd), top + barHeight),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityRibbonPainter old) {
    return old.chartContentWidth != chartContentWidth ||
        old.points != points ||
        old.pointFractions != pointFractions;
  }
}

/// Dedicated Canvas painter for Data Point Circles & Zoom-Triggered Value Badges
class _TimelineDotsAndBadgesPainter extends CustomPainter {
  const _TimelineDotsAndBadgesPainter({
    required this.points,
    required this.pointFractions,
    required this.plotMinFuel,
    required this.plotMaxFuel,
    required this.plotMaxSpeed,
    required this.plotAreaHeight,
    required this.chartContentWidth,
    required this.scale,
    required this.showFuel,
    required this.showSpeed,
    required this.lastKnownFuel,
  });

  final List<FuelTelemetryPoint> points;
  final List<double> pointFractions;
  final double plotMinFuel;
  final double plotMaxFuel;
  final double plotMaxSpeed;
  final double plotAreaHeight;
  final double chartContentWidth;
  final double scale;
  final bool showFuel;
  final bool showSpeed;
  final double lastKnownFuel;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || pointFractions.length != points.length) return;

    if (scale <= 1.08) {
      return;
    }

    final int total = points.length;
    final bool showNumbers = scale > 1.25;

    final Paint fuelDotPaint = Paint()
      ..color = const Color(0xFF0284C7)
      ..style = PaintingStyle.fill;

    final Paint speedDotPaint = Paint()
      ..color = const Color(0xFFEA580C)
      ..style = PaintingStyle.fill;

    final Paint whiteBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    const double dotRadius = 3.6;
    double lastBadgeX = -999.0;

    for (int i = 0; i < total; i++) {
      final FuelTelemetryPoint pt = points[i];
      final double px = (pointFractions[i] * chartContentWidth)
          .clamp(0.0, chartContentWidth);
      double? pySpeed;
      final bool drawBadge = showNumbers && (px - lastBadgeX) >= 34.0;
      if (drawBadge) {
        lastBadgeX = px;
      }

      // 1. Draw Speed Dot & Badge
      if (showSpeed) {
        final double speedFraction = (pt.speed / plotMaxSpeed).clamp(0.0, 1.0);
        pySpeed = (1.0 - speedFraction) * plotAreaHeight;
        final Offset speedOffset = Offset(px, pySpeed);

        canvas.drawCircle(speedOffset, dotRadius, speedDotPaint);
        canvas.drawCircle(speedOffset, dotRadius, whiteBorderPaint);

        if (drawBadge) {
          _drawValueBadge(
            canvas: canvas,
            text: '${pt.speed.round()}',
            anchor: speedOffset,
            color: const Color(0xFFEA580C),
            bgColor: const Color(0xFFFFEDD5),
            isAbove: true,
          );
        }
      }

      // 2. Draw Fuel Dot & Badge
      if (showFuel) {
        double fVal = pt.filteredFuel > 0 ? pt.filteredFuel : pt.displayFuel;
        if (fVal <= 0.0 && lastKnownFuel > 0.0) {
          fVal = lastKnownFuel;
        }
        final double fuelFraction =
            ((fVal - plotMinFuel) / (plotMaxFuel - plotMinFuel)).clamp(0.0, 1.0);
        final double pyFuel = (1.0 - fuelFraction) * plotAreaHeight;
        final Offset fuelOffset = Offset(px, pyFuel);

        canvas.drawCircle(fuelOffset, dotRadius, fuelDotPaint);
        canvas.drawCircle(fuelOffset, dotRadius, whiteBorderPaint);

        if (drawBadge) {
          final bool placeAbove =
              !showSpeed || pySpeed == null || pyFuel <= pySpeed;
          _drawValueBadge(
            canvas: canvas,
            text: '${fVal.round()}',
            anchor: fuelOffset,
            color: const Color(0xFF0284C7),
            bgColor: const Color(0xFFE0F2FE),
            isAbove: placeAbove,
          );
        }
      }
    }
  }

  void _drawValueBadge({
    required Canvas canvas,
    required String text,
    required Offset anchor,
    required Color color,
    required Color bgColor,
    required bool isAbove,
  }) {
    final TextSpan span = TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
    );
    final TextPainter tp = TextPainter(
      text: span,
      textAlign: TextAlign.center,
      textDirection: ui.TextDirection.ltr,
    );
    tp.layout();

    const double hPad = 3.5;
    const double vPad = 1.5;
    final double badgeW = tp.width + (hPad * 2);
    final double badgeH = tp.height + (vPad * 2);

    final double topY =
        isAbove ? anchor.dy - badgeH - 5.0 : anchor.dy + 5.0;
    final double leftX = anchor.dx - (badgeW / 2);

    final RRect pillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(leftX, topY, badgeW, badgeH),
      const Radius.circular(4.0),
    );

    final Paint pillPaint = Paint()
      ..color = bgColor.withOpacity(0.94)
      ..style = PaintingStyle.fill;
    final Paint borderPaint = Paint()
      ..color = color.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawRRect(pillRect, pillPaint);
    canvas.drawRRect(pillRect, borderPaint);

    tp.paint(canvas, Offset(leftX + hPad, topY + vPad));
  }

  @override
  bool shouldRepaint(covariant _TimelineDotsAndBadgesPainter old) {
    return old.scale != scale ||
        old.chartContentWidth != chartContentWidth ||
        old.showFuel != showFuel ||
        old.showSpeed != showSpeed ||
        old.points != points ||
        old.pointFractions != pointFractions;
  }
}

/// Translucent Speech-Bubble Callout Widget
/// - Distinct callout pointer triangle touching data spot
/// - Translucent charcoal navy background letting fuel curve shine through
/// - Formatted human-readable odometer with comma separators
/// - Fuel level accompanied by tank fill percentage
class SpeechBubbleTooltip extends StatelessWidget {
  const SpeechBubbleTooltip({
    required this.point,
    required this.fuel,
    this.tankCapacity = 300.0,
    this.arrowPointsDown = true,
    this.arrowXOffset = 0.5,
    super.key,
  });

  final FuelTelemetryPoint point;
  final double fuel;
  final double tankCapacity;
  final bool arrowPointsDown;
  final double arrowXOffset;

  @override
  Widget build(BuildContext context) {
    final String timeStr =
        DateFormat('yyyy-MM-dd HH:mm:ss').format(point.timestamp);

    final int fuelPct = tankCapacity > 0
        ? ((fuel / tankCapacity) * 100).round().clamp(0, 100)
        : 0;
    final String fuelStr = 'Fuel : ${fuel.toStringAsFixed(1)} L ($fuelPct%)';

    final String statusStr = point.speed > 6
        ? 'Moving • ${point.speed.round()} km/h'
        : (point.ignition ? 'Idle (Engine ON)' : 'Parked (Engine OFF)');

    double odoKm = point.odo;
    if (odoKm > 10000000) {
      odoKm = odoKm / 1000.0;
    }
    final String odoStr = odoKm > 0
        ? 'Odo : ${NumberFormat('#,##0.0').format(odoKm)} km'
        : 'Odo : -';

    return CustomPaint(
      painter: _SpeechBubblePainter(
        color: const Color(0x942B3441), // Translucent charcoal grey matching Image 1 (~58% opacity)
        borderColor: Colors.white.withOpacity(0.25),
        arrowPointsDown: arrowPointsDown,
        arrowXFraction: arrowXOffset,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          arrowPointsDown ? 9 : 17,
          12,
          arrowPointsDown ? 17 : 9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time_rounded,
                    color: Color(0xFF94A3B8), size: 12),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      timeStr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.water_drop_rounded,
                    color: Color(0xFF38BDF8), size: 12),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      fuelStr,
                      style: const TextStyle(
                        color: Color(0xFFE0F2FE),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  point.speed > 6
                      ? Icons.navigation_rounded
                      : (point.ignition
                          ? Icons.power_rounded
                          : Icons.pause_circle_rounded),
                  color: point.speed > 6
                      ? const Color(0xFF4ADE80)
                      : (point.ignition
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFF94A3B8)),
                  size: 12,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      statusStr,
                      style: TextStyle(
                        color: point.speed > 6
                            ? const Color(0xFF4ADE80)
                            : (point.ignition
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFFCBD5E1)),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.speed_rounded,
                    color: Color(0xFF94A3B8), size: 12),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      odoStr,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// CustomPainter that renders a speech-bubble card with a triangular pointer
class _SpeechBubblePainter extends CustomPainter {
  const _SpeechBubblePainter({
    required this.color,
    required this.borderColor,
    this.arrowPointsDown = true,
    this.arrowXFraction = 0.5,
  });

  static const double arrowWidth = 14.0;
  static const double arrowHeight = 9.0;
  static const double radius = 6.0;

  final Color color;
  final Color borderColor;
  final bool arrowPointsDown;
  final double arrowXFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final Paint borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    final Path path = Path();
    final double bodyTop = arrowPointsDown ? 0.0 : arrowHeight;
    final double bodyBottom =
        arrowPointsDown ? size.height - arrowHeight : size.height;
    final double arrowCenterX = (size.width * arrowXFraction)
        .clamp(radius + (arrowWidth / 2), size.width - radius - (arrowWidth / 2));

    final Rect bodyRect = Rect.fromLTRB(0, bodyTop, size.width, bodyBottom);
    final RRect bodyRRect =
        RRect.fromRectAndRadius(bodyRect, const Radius.circular(radius));

    path.addRRect(bodyRRect);

    // Add arrow triangle
    final Path arrowPath = Path();
    if (arrowPointsDown) {
      arrowPath.moveTo(arrowCenterX - (arrowWidth / 2), bodyBottom);
      arrowPath.lineTo(arrowCenterX, size.height);
      arrowPath.lineTo(arrowCenterX + (arrowWidth / 2), bodyBottom);
      arrowPath.close();
    } else {
      arrowPath.moveTo(arrowCenterX - (arrowWidth / 2), bodyTop);
      arrowPath.lineTo(arrowCenterX, 0.0);
      arrowPath.lineTo(arrowCenterX + (arrowWidth / 2), bodyTop);
      arrowPath.close();
    }

    final Path combined = Path.combine(PathOperation.union, path, arrowPath);

    canvas.drawPath(combined, fillPaint);
    canvas.drawPath(combined, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpeechBubblePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.arrowPointsDown != arrowPointsDown ||
        oldDelegate.arrowXFraction != arrowXFraction;
  }
}
