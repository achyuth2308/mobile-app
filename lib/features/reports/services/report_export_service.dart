import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../../../core/utils/formatters.dart';
import '../../../core/utils/geocoder.dart';
import '../../../data/models/report_models.dart';
import 'download_helper/download_helper.dart';

class ReportExportService {
  const ReportExportService._();

  static String? _cachedLogoDataUri;

  static Future<String?> _getLogoDataUri() async {
    if (_cachedLogoDataUri != null) return _cachedLogoDataUri;
    try {
      final ByteData data =
          await rootBundle.load('assets/images/fuel_tracks_logo.png');
      final String b64 = base64Encode(data.buffer.asUint8List());
      _cachedLogoDataUri = 'data:image/png;base64,$b64';
      return _cachedLogoDataUri;
    } catch (_) {
      return null;
    }
  }

  static Future<List<List<dynamic>>> _buildRowsForTypeAsync(
    ReportType type,
    List<ReportRow> rows,
  ) async {
    final List<List<dynamic>> tableData = _buildRowsForType(type, rows);
    if ((type != ReportType.consolidated &&
            type != ReportType.fuelConsolidated) ||
        tableData.length <= 1) {
      return tableData;
    }

    final Map<String, Future<String>> cache = <String, Future<String>>{};
    Future<String> resolveLoc(String? existing, double? lat, double? lng) async {
      if (existing != null && existing.trim().isNotEmpty) {
        return existing.trim();
      }
      if (lat == null || lng == null || (lat == 0 && lng == 0)) {
        return '-';
      }
      final String key = '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';
      final Future<String> future = cache.putIfAbsent(
        key,
        () => Geocoder.getAddress(lat, lng).then(
          (String addr) => addr.trim().isNotEmpty
              ? addr.trim()
              : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
          onError: (_) => '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
        ),
      );
      return future;
    }

    final List<List<String>> resolved = await Future.wait(
      rows.map((ReportRow r) async {
        final String from = await resolveLoc(r.fromLocation, r.startLat, r.startLng);
        final String to = await resolveLoc(r.toLocation, r.endLat, r.endLng);
        return <String>[from, to];
      }),
    );

    for (int i = 0; i < rows.length && (i + 1) < tableData.length; i++) {
      final List<dynamic> rowCells = tableData[i + 1];
      if (rowCells.length >= 2) {
        rowCells[rowCells.length - 2] = resolved[i][0];
        rowCells[rowCells.length - 1] = resolved[i][1];
      }
    }
    return tableData;
  }

  static List<List<dynamic>> _buildRowsForType(ReportType type, List<ReportRow> rows) {
    final List<List<dynamic>> tableData = <List<dynamic>>[];

    switch (type) {
      case ReportType.trip:
        tableData.add(<dynamic>[
          'Start Time',
          'Start Lat',
          'Start Lng',
          'End Time',
          'End Lat',
          'End Lng',
          'Duration (HH:MM:SS)',
          'Moving Time (HH:MM:SS)',
          'Distance (KM)',
          'Max Speed (km/h)',
          'Avg Speed (km/h)',
          'Vehicle',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            Fmt.dateTimeWeb(r.startTime),
            r.startLat ?? '',
            r.startLng ?? '',
            Fmt.dateTimeWeb(r.endTime),
            r.endLat ?? '',
            r.endLng ?? '',
            Fmt.durationWeb(r.durationSecVal),
            Fmt.durationWeb(r.movingSeconds),
            r.distanceTravelled?.toStringAsFixed(2) ?? '',
            r.maxSpeedVal?.toStringAsFixed(0) ?? '',
            r.avgSpeedVal?.toStringAsFixed(0) ?? '',
            r.vehicleName ?? '',
          ]);
        }
        break;

      case ReportType.distance:
        tableData.add(<dynamic>[
          'Vehicle',
          'Plate',
          'Org',
          'Date',
          'Start Odometer',
          'End Odometer',
          'Distance Travelled (KM)',
          'Points Logged',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '',
            r.plate ?? '-',
            r.orgName ?? 'FuelTracks',
            Fmt.dateWeb(r.date),
            r.startOdometer?.toStringAsFixed(0) ?? '',
            r.endOdometer?.toStringAsFixed(0) ?? '',
            '${r.distanceTravelled?.toStringAsFixed(0) ?? '0'} km',
            r.pointCount,
          ]);
        }
        break;

      case ReportType.overspeeding:
        tableData.add(<dynamic>[
          'Vehicle',
          'Date & Time',
          'OverSpeed (km/h)',
          'OverSpeed Duration',
          'Driver Name',
          'Driver Mobile Number',
          'Latitude',
          'Longitude',
          'Distance Covered (KM)',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '',
            Fmt.dateTimeWeb(r.startTime),
            r.maxSpeedVal?.toStringAsFixed(0) ?? '',
            Fmt.durationWeb(r.durationSecVal),
            r.driverName ?? '-',
            r.driverPhone ?? '-',
            r.latitude ?? '',
            r.longitude ?? '',
            r.distanceTravelled?.toStringAsFixed(2) ?? '0.00',
          ]);
        }
        break;

      case ReportType.stoppages:
      case ReportType.idle:
        tableData.add(<dynamic>[
          'Vehicle',
          'Status',
          'Start Time',
          'End Time',
          'Duration (HH:MM:SS)',
          'Latitude',
          'Longitude',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '',
            r.status ?? (type == ReportType.idle ? 'Idle' : 'Parked'),
            Fmt.dateTimeWeb(r.startTime),
            Fmt.dateTimeWeb(r.endTime),
            Fmt.durationWeb(r.durationSecVal),
            r.latitude ?? '',
            r.longitude ?? '',
          ]);
        }
        break;

      case ReportType.individual:
        tableData.add(<dynamic>[
          'Plate',
          'Total Distance (km)',
          'Running Time (HH:MM:SS)',
          'Idle Time (HH:MM:SS)',
          'Stoppage Time (HH:MM:SS)',
          'Total Time (HH:MM:SS)',
          'Trip Count',
          'Stoppages',
          'Overspeeding',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.plate?.isNotEmpty == true ? r.plate! : (r.vehicleName ?? '-'),
            '${r.distanceTravelled?.toStringAsFixed(0) ?? '0'} km',
            Fmt.secsToHms(r.runningSeconds ?? r.runningMins * 60),
            Fmt.secsToHms(r.idleSeconds ?? r.idleMins * 60),
            Fmt.secsToHms(r.stoppedSeconds ?? r.stoppedMins * 60),
            Fmt.secsToHms(r.totalSeconds),
            r.tripCount,
            r.stoppageCount,
            r.overspeedingCount,
          ]);
        }
        break;

      case ReportType.consolidated:
        tableData.add(<dynamic>[
          'Vehicle',
          'Date',
          'Distance Travelled (km)',
          'Running Time (HH:MM:SS)',
          'Stopping Time (HH:MM:SS)',
          'Idle Time (HH:MM:SS)',
          'Engine On Time (HH:MM:SS)',
          'Trip Count',
          'Stoppage Count',
          'Overspeeding Count',
          'From Location',
          'To Location',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '-',
            _fmtDate(r.date ?? r.timestamp),
            r.distanceTravelled?.toStringAsFixed(1) ?? '0',
            Fmt.secsToHms(r.runningSeconds ?? r.runningMins * 60),
            Fmt.secsToHms(r.stoppedSeconds ?? r.stoppedMins * 60),
            Fmt.secsToHms(r.idleSeconds ?? r.idleMins * 60),
            Fmt.secsToHms((r.engineOnHours * 3600).round()),
            r.tripCount,
            r.stoppageCount,
            r.overspeedingCount,
            r.fromLocation ?? '',
            r.toLocation ?? '',
          ]);
        }
        break;

      case ReportType.fuelConsolidated:
        tableData.add(<dynamic>[
          'Vehicle',
          'Date',
          'Starting Fuel (L)',
          'Ending Fuel (L)',
          'Consumption (L)',
          'Filling (L)',
          'Theft / Drain (L)',
          'Mileage (km/L)',
          'Hourly Consumption (L/h)',
          'Distance Travelled (km)',
          'Engine Run Time (HH:MM:SS)',
          'Start Location',
          'End Location',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '-',
            _fmtDate(r.date ?? r.timestamp),
            r.startFuel?.toStringAsFixed(1) ?? '',
            r.endFuel?.toStringAsFixed(1) ?? '',
            r.consumption?.toStringAsFixed(1) ?? '',
            r.filling?.toStringAsFixed(1) ?? '',
            r.theft?.toStringAsFixed(1) ?? '',
            r.kmpl?.toStringAsFixed(1) ?? '',
            r.lph?.toStringAsFixed(1) ?? '',
            r.distanceTravelled?.toStringAsFixed(1) ?? '0',
            Fmt.secsToHms((r.engineOnHours * 3600).round()),
            r.fromLocation ?? '',
            r.toLocation ?? '',
          ]);
        }
        break;

      case ReportType.geofenceTransit:
        tableData.add(<dynamic>[
          'Vehicle',
          'Plate',
          'Trip Type',
          'Origin Geofence',
          'Departure Time',
          'Destination Geofence',
          'Arrival Time',
          'Duration',
          'Distance (km)',
          'Avg Speed (km/h)',
          'Max Speed (km/h)',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '-',
            r.plate ?? '-',
            r.tripLabel ?? 'Corridor Trip',
            r.fromGeofenceName ?? 'Location A',
            Fmt.dateTimeWeb(r.departureTime ?? r.startTime),
            r.toGeofenceName ?? 'Location B',
            Fmt.dateTimeWeb(r.arrivalTime ?? r.endTime),
            r.durationFormatted ?? Fmt.durationWeb(r.durationSecVal),
            r.distanceTravelled?.toStringAsFixed(2) ?? '0.00',
            r.avgSpeedVal?.toStringAsFixed(0) ?? '-',
            r.maxSpeedVal?.toStringAsFixed(0) ?? '-',
          ]);
        }
        break;

      case ReportType.geofenceSinglePlace:
        tableData.add(<dynamic>[
          'Vehicle',
          'Plate',
          'Place / Geofence',
          'Entry Time',
          'Exit Time',
          'Duration Inside',
          'Idle Time Inside',
          'Max Speed Inside (km/h)',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '-',
            r.plate ?? '-',
            r.geofenceName ?? '-',
            Fmt.dateTimeWeb(r.entryTime ?? r.startTime),
            r.exitTime != null ? Fmt.dateTimeWeb(r.exitTime) : 'Inside / Active',
            r.durationFormatted ?? Fmt.durationWeb(r.durationSecVal),
            r.idleSecondsInside != null && r.idleSecondsInside! > 0
                ? Fmt.durationWeb(r.idleSecondsInside)
                : '0m',
            r.maxSpeedVal?.toStringAsFixed(0) ?? '-',
          ]);
        }
        break;

      case ReportType.dailyTrip:
        tableData.add(<dynamic>[
          'Date',
          'Vehicle',
          'Plate',
          'Start Time',
          'Start Location (Lat,Lng)',
          'End Time',
          'End Location (Lat,Lng)',
          'Total Distance (KM)',
          'Driving Time (HH:MM:SS)',
          'Stoppage Time (HH:MM:SS)',
          'Total Span (HH:MM:SS)',
          'Stops Count',
          'Legs Count',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            Fmt.dateWeb(r.date ?? r.startTime),
            r.vehicleName ?? '-',
            r.plate ?? '-',
            Fmt.dateTimeWeb(r.startTime),
            '${r.startLat ?? ''}, ${r.startLng ?? ''}',
            Fmt.dateTimeWeb(r.endTime),
            '${r.endLat ?? ''}, ${r.endLng ?? ''}',
            (r.totalDistanceVal ?? 0.0).toStringAsFixed(2),
            Fmt.durationWeb(r.drivingSeconds),
            Fmt.durationWeb(r.stoppedSeconds),
            Fmt.durationWeb(r.totalSpanSeconds),
            r.stopsCount,
            r.legsCount,
          ]);
        }
        break;

      case ReportType.ignition:
        tableData.add(<dynamic>[
          'Vehicle',
          'Plate',
          'Event Status',
          'Event Time',
          'Latitude',
          'Longitude',
        ]);
        for (final ReportRow r in rows) {
          tableData.add(<dynamic>[
            r.vehicleName ?? '-',
            r.plate ?? '-',
            (r.eventType ?? 'ON').toUpperCase(),
            Fmt.dateTimeWeb(r.deviceTime ?? r.startTime),
            r.latitude ?? '',
            r.longitude ?? '',
          ]);
        }
        break;

      default:
        if (rows.isNotEmpty) {
          final List<String> headers = rows.first.cells.keys.toList();
          tableData.add(headers);
          for (final ReportRow r in rows) {
            tableData.add(headers.map((String h) => r.cells[h] ?? '').toList());
          }
        }
        break;
    }

    return tableData;
  }

  static String _buildCsvString(List<List<dynamic>> tableData) {
    final StringBuffer sb = StringBuffer();
    for (final List<dynamic> row in tableData) {
      sb.writeln(row.map((dynamic e) {
        final String s = e.toString();
        if (s.contains(',') || s.contains('"') || s.contains('\n')) {
          return '"${s.replaceAll('"', '""')}"';
        }
        return s;
      }).join(','));
    }
    return sb.toString();
  }

  static String _fmtDate(DateTime? dt) {
    if (dt == null) return '-';
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    return '$d-$m-$y';
  }

  /// Returns 2-column key-value summary rows: `[labelA, valA, labelB, valB]`.
  static List<List<String>> _buildSummaryPairs({
    required ReportType type,
    required List<ReportRow> rows,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (type != ReportType.consolidated &&
        type != ReportType.fuelConsolidated) {
      return const <List<String>>[];
    }

    final String fromStr = _fmtDate(startDate);
    final String toStr = _fmtDate(endDate);

    if (type == ReportType.consolidated) {
      double totalKm = 0;
      int runSec = 0;
      int idleSec = 0;
      int stopSec = 0;
      int engSec = 0;
      for (final ReportRow r in rows) {
        totalKm += r.distanceTravelled ?? r.distanceKm ?? 0;
        final int rSec = r.runningSeconds ?? r.runningMins * 60;
        final int iSec = r.idleSeconds ?? r.idleMins * 60;
        final int sSec = r.stoppedSeconds ?? r.stoppedMins * 60;
        final int eSec = r.engineOnHours > 0
            ? (r.engineOnHours * 3600).round()
            : (rSec + iSec);
        runSec += rSec;
        idleSec += iSec;
        stopSec += sSec;
        engSec += eSec;
      }
      return <List<String>>[
        <String>['From Date', fromStr, 'To Date', toStr],
        <String>[
          'Total Vehicles',
          '${rows.length}',
          'Total Distance (km)',
          totalKm.toStringAsFixed(1),
        ],
        <String>[
          'Total Running',
          Fmt.secsToHms(runSec),
          'Total Idle',
          Fmt.secsToHms(idleSec),
        ],
        <String>[
          'Total Stopped',
          Fmt.secsToHms(stopSec),
          'Total Engine ON',
          Fmt.secsToHms(engSec),
        ],
      ];
    }

    // ReportType.fuelConsolidated
    double totalConsumed = 0;
    double totalFill = 0;
    double totalTheft = 0;
    double totalKm = 0;
    int engSec = 0;
    for (final ReportRow r in rows) {
      totalConsumed += r.consumption ?? 0;
      totalFill += r.filling ?? 0;
      totalTheft += r.theft ?? 0;
      totalKm += r.distanceTravelled ?? r.distanceKm ?? 0;
      engSec += (r.engineOnHours * 3600).round();
    }
    return <List<String>>[
      <String>['From Date', fromStr, 'To Date', toStr],
      <String>[
        'Total Fuel Consumption (L)',
        totalConsumed.toStringAsFixed(2),
        'Total Fuel Fill (L)',
        totalFill.toStringAsFixed(2),
      ],
      <String>[
        'Total Distance (km)',
        totalKm.toStringAsFixed(1),
        'Total Fuel Theft (L)',
        totalTheft.toStringAsFixed(2),
      ],
      <String>[
        'Total Engine Run Time',
        Fmt.secsToHms(engSec),
        'Total Vehicles',
        '${rows.length}',
      ],
    ];
  }

  static Future<void> exportCsv({
    required ReportType type,
    required List<ReportRow> rows,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (rows.isEmpty) return;

    final List<List<dynamic>> tableData =
        await _buildRowsForTypeAsync(type, rows);
    final List<List<String>> summaryPairs = _buildSummaryPairs(
      type: type,
      rows: rows,
      startDate: startDate,
      endDate: endDate,
    );
    final String generatedAt = DateTime.now().toLocal().toString().split('.')[0];
    final List<List<dynamic>> brandedData = <List<dynamic>>[
      <dynamic>['FUEL TRACKS - Fleet Management'],
      <dynamic>['Report', type.label],
      <dynamic>['Generated', generatedAt],
      <dynamic>['Total Records', rows.length],
      if (summaryPairs.isNotEmpty) ...<List<dynamic>>[
        <dynamic>[],
        ...summaryPairs,
      ],
      <dynamic>[],
      ...tableData,
    ];
    final String csv = _buildCsvString(brandedData);
    final String fileName = '${type.name}_report_${DateTime.now().millisecondsSinceEpoch}.csv';

    await downloadFileUniversal(
      content: csv,
      fileName: fileName,
      mimeType: 'text/csv;charset=utf-8',
    );
  }

  static Future<void> exportExcel({
    required ReportType type,
    required List<ReportRow> rows,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (rows.isEmpty) return;

    final List<List<dynamic>> tableData =
        await _buildRowsForTypeAsync(type, rows);
    if (tableData.isEmpty) return;

    final List<List<String>> summaryPairs = _buildSummaryPairs(
      type: type,
      rows: rows,
      startDate: startDate,
      endDate: endDate,
    );
    final String? logoUri = await _getLogoDataUri();
    final List<dynamic> headers = tableData.first;
    final List<List<dynamic>> dataRows = tableData.sublist(1);
    final String generatedAt = DateTime.now().toLocal().toString().split('.')[0];

    final StringBuffer html = StringBuffer();
    html.writeln('<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">');
    html.writeln('<head><meta charset="utf-8"></head><body>');
    html.writeln('<table border="0" cellpadding="4" cellspacing="0">');
    if (logoUri != null) {
      html.writeln('<tr style="height:56px;"><td colspan="${headers.length}" height="56" style="height:56px;vertical-align:middle;"><img src="$logoUri" height="44" /></td></tr>');
    }
    html.writeln('<tr><td colspan="${headers.length}" style="font-size:16px;font-weight:bold;color:#0F172A;">${type.label}</td></tr>');
    html.writeln('<tr><td colspan="${headers.length}" style="font-size:11px;color:#64748B;">Generated: $generatedAt | Total Records: ${dataRows.length}</td></tr>');
    html.writeln('<tr><td colspan="${headers.length}"></td></tr>');
    html.writeln('</table>');
    if (summaryPairs.isNotEmpty) {
      html.writeln('<table border="1" cellpadding="6" cellspacing="0" style="border-collapse:collapse;font-family:Arial,sans-serif;font-size:11px;margin-bottom:12px;">');
      for (final List<String> pair in summaryPairs) {
        html.writeln('<tr>');
        html.writeln('<td style="background-color:#ECFDF5;color:#065F46;font-weight:bold;">${pair[0]}</td>');
        html.writeln('<td style="background-color:#F8FAFC;font-weight:bold;color:#0F172A;">${pair[1]}</td>');
        html.writeln('<td style="background-color:#ECFDF5;color:#065F46;font-weight:bold;">${pair[2]}</td>');
        html.writeln('<td style="background-color:#F8FAFC;font-weight:bold;color:#0F172A;">${pair[3]}</td>');
        html.writeln('</tr>');
      }
      html.writeln('</table><br/>');
    }
    html.writeln('<table border="1" cellpadding="6" cellspacing="0" style="border-collapse:collapse;font-family:Arial,sans-serif;font-size:11px;">');
    html.writeln('<thead><tr>');
    for (final dynamic h in headers) {
      html.writeln('<th style="background-color:#1E293B;color:#FFFFFF;font-weight:bold;text-align:left;">$h</th>');
    }
    html.writeln('</tr></thead><tbody>');
    for (int i = 0; i < dataRows.length; i++) {
      final String bg = i.isEven ? '#FFFFFF' : '#F8FAFC';
      html.writeln('<tr style="background-color:$bg;">');
      for (final dynamic cell in dataRows[i]) {
        html.writeln('<td>$cell</td>');
      }
      html.writeln('</tr>');
    }
    html.writeln('</tbody></table></body></html>');

    final String fileName = '${type.name}_report_${DateTime.now().millisecondsSinceEpoch}.xls';

    await downloadFileUniversal(
      content: html.toString(),
      fileName: fileName,
      mimeType: 'application/vnd.ms-excel;charset=utf-8',
    );
  }

  static Future<void> exportPdf({
    required ReportType type,
    required List<ReportRow> rows,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (rows.isEmpty) return;

    final List<List<dynamic>> tableData =
        await _buildRowsForTypeAsync(type, rows);
    if (tableData.isEmpty) return;

    final List<List<String>> summaryPairs = _buildSummaryPairs(
      type: type,
      rows: rows,
      startDate: startDate,
      endDate: endDate,
    );
    final String? logoUri = await _getLogoDataUri();
    final List<dynamic> headers = tableData.first;
    final List<List<dynamic>> dataRows = tableData.sublist(1);

    final StringBuffer html = StringBuffer();
    html.writeln('<!DOCTYPE html>');
    html.writeln('<html><head><meta charset="utf-8">');
    html.writeln('<title>${type.label} - FuelTracks Report</title>');
    html.writeln('<style>');
    html.writeln('@media print { @page { size: landscape; margin: 12mm; } }');
    html.writeln('body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; margin: 24px; color: #0F172A; }');
    html.writeln('.header { display: flex; justify-content: space-between; align-items: center; border-bottom: 2px solid #2563EB; padding-bottom: 12px; margin-bottom: 16px; }');
    html.writeln('.brand { display: flex; align-items: center; gap: 14px; }');
    html.writeln('.logo { height: 44px; width: auto; object-fit: contain; }');
    html.writeln('.title { font-size: 20px; font-weight: 700; color: #1E293B; margin: 0; }');
    html.writeln('.meta { font-size: 12px; color: #64748B; margin-top: 4px; }');
    html.writeln('.badge { background: #EFF6FF; color: #2563EB; font-weight: 700; font-size: 11px; padding: 4px 10px; border-radius: 6px; }');
    html.writeln('table.summary { width: 100%; border-collapse: collapse; font-size: 11px; margin-bottom: 14px; border: 1px solid #A7F3D0; }');
    html.writeln('table.summary td { padding: 7px 10px; border: 1px solid #D1FAE5; }');
    html.writeln('table.summary td.s-lbl { background: #ECFDF5; color: #065F46; font-weight: 700; width: 22%; }');
    html.writeln('table.summary td.s-val { background: #F7FDF9; color: #0F172A; font-weight: 700; width: 28%; }');
    html.writeln('table.main { width: 100%; border-collapse: collapse; font-size: 11px; margin-top: 12px; }');
    html.writeln('th { background: #1E293B; color: #FFFFFF; font-weight: 700; text-align: left; padding: 8px 10px; white-space: nowrap; }');
    html.writeln('td { padding: 7px 10px; border-bottom: 1px solid #F1F5F9; color: #334155; }');
    html.writeln('tr:nth-child(even) td { background: #F8FAFC; }');
    html.writeln('.footer { margin-top: 24px; text-align: right; font-size: 10px; color: #94A3B8; }');
    html.writeln('</style>');
    html.writeln('</head><body>');
    html.writeln('<div class="header">');
    html.writeln('  <div class="brand">');
    if (logoUri != null) {
      html.writeln('    <img class="logo" src="$logoUri" alt="FuelTracks Logo" />');
    }
    html.writeln('    <div>');
    html.writeln('      <h1 class="title">${type.label}</h1>');
    html.writeln('      <div class="meta">Generated: ${DateTime.now().toLocal().toString().split(".")[0]} · Total Records: ${dataRows.length}</div>');
    html.writeln('    </div>');
    html.writeln('  </div>');
    html.writeln('  <div class="badge">FuelTracks Fleet Management</div>');
    html.writeln('</div>');
    if (summaryPairs.isNotEmpty) {
      html.writeln('<table class="summary">');
      html.writeln('  <tbody>');
      for (final List<String> pair in summaryPairs) {
        html.writeln('    <tr>');
        html.writeln('      <td class="s-lbl">${pair[0]}</td>');
        html.writeln('      <td class="s-val">${pair[1]}</td>');
        html.writeln('      <td class="s-lbl">${pair[2]}</td>');
        html.writeln('      <td class="s-val">${pair[3]}</td>');
        html.writeln('    </tr>');
      }
      html.writeln('  </tbody>');
      html.writeln('</table>');
    }
    html.writeln('<table class="main">');
    html.writeln('  <thead><tr>');
    for (final dynamic h in headers) {
      html.writeln('    <th>$h</th>');
    }
    html.writeln('  </tr></thead>');
    html.writeln('  <tbody>');
    for (final List<dynamic> row in dataRows) {
      html.writeln('    <tr>');
      for (final dynamic cell in row) {
        html.writeln('      <td>$cell</td>');
      }
      html.writeln('    </tr>');
    }
    html.writeln('  </tbody>');
    html.writeln('</table>');
    html.writeln('<div class="footer">Confidential · FuelTracks Fleet Operations</div>');
    html.writeln('</body></html>');

    final String fileName = '${type.name}_report_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await openPrintablePdfUniversal(
      htmlContent: html.toString(),
      fileName: fileName,
    );
  }
}
