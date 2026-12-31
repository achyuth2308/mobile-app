import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';

class VehicleRepository {
  VehicleRepository(this._api);

  final ApiClient _api;

  /// `GET /api/vehicles` — the authoritative fleet snapshot.
  ///
  /// Also used as the **foreground re-sync** after the app returns from the
  /// background, before the socket is reconnected.
  Future<List<Vehicle>> getVehicles({CancelToken? cancelToken}) async {
    final dynamic res =
        await _api.get<dynamic>('/vehicles', cancelToken: cancelToken);

    return asMapList(res)
        .map(Vehicle.fromJson)
        .where((Vehicle v) => v.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<Vehicle> getVehicle(String id) async {
    final dynamic res = await _api.get<dynamic>('/vehicles/$id');
    final Map<String, dynamic> map =
        res is Map<String, dynamic> ? res : <String, dynamic>{};
    return Vehicle.fromJson(map);
  }

  /// `GET /api/admin/groups` — Authoritative groups assigned to the logged-in user.
  Future<List<Map<String, dynamic>>> getAssignedGroups({CancelToken? cancelToken}) async {
    try {
      final dynamic res =
          await _api.get<dynamic>('/admin/groups', cancelToken: cancelToken);
      return asMapList(res);
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  /// `GET /api/vehicles/:id/history` — raw GPS fixes for playback.
  Future<List<TrackPoint>> getHistory({
    required String vehicleId,
    required DateTime start,
    required DateTime end,
    int limit = 20000,
    CancelToken? cancelToken,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicles/$vehicleId/history',
      query: <String, dynamic>{
        'startDate': start.toUtc().toIso8601String(),
        'endDate': end.toUtc().toIso8601String(),
        'from': start.toUtc().toIso8601String(),
        'to': end.toUtc().toIso8601String(),
        'limit': limit,
      },
      cancelToken: cancelToken,
    );

    final List<Map<String, dynamic>> list = asMapList(res);
    return list
        .map(TrackPoint.fromJson)
        .where((TrackPoint p) => p.isValid)
        .toList(growable: false);
  }

  /// `GET /api/vehicles/:id/route` — coordinate list for the polyline.
  /// Falls back to /history when the route endpoint is unavailable.
  Future<List<TrackPoint>> getRoute({
    required String vehicleId,
    required DateTime start,
    required DateTime end,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicles/$vehicleId/route',
      query: <String, dynamic>{
        'startDate': start.toUtc().toIso8601String(),
        'endDate': end.toUtc().toIso8601String(),
        'from': start.toUtc().toIso8601String(),
        'to': end.toUtc().toIso8601String(),
        'limit': 100000,
      },
    );

    final List<TrackPoint> pts = asMapList(res)
        .map(TrackPoint.fromJson)
        .where((TrackPoint p) => p.isValid)
        .toList();

    // Some deployments return a bare [[lat,lng], ...] array.
    if (pts.isEmpty && res is List) {
      final List<TrackPoint> raw = <TrackPoint>[];
      for (final dynamic e in res) {
        if (e is List && e.length >= 2) {
          raw.add(TrackPoint(
            latitude: toDouble(e[0]) ?? 0,
            longitude: toDouble(e[1]) ?? 0,
            timestamp: DateTime.now(),
          ));
        }
      }
      return raw;
    }
    return pts;
  }

  /// `GET /api/vehicles/:id/report` — daily aggregate for the detail header.
  Future<Map<String, dynamic>> getDailyReport({
    required String vehicleId,
    DateTime? date,
  }) async {
    final DateTime d = date ?? DateTime.now();
    final dynamic res = await _api.get<dynamic>(
      '/vehicles/$vehicleId/report',
      query: <String, dynamic>{
        'date': '${d.year}-${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}',
      },
    );
    if (res is Map<String, dynamic>) return res;
    return <String, dynamic>{};
  }

  Future<List<Trip>> getTrips({
    required String vehicleId,
    required DateTime start,
    required DateTime end,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/reports/trip',
      query: <String, dynamic>{
        'vehicleId': vehicleId,
        'startDate': start.toUtc().toIso8601String(),
        'endDate': end.toUtc().toIso8601String(),
      },
    );
    return asMapList(res).map(Trip.fromJson).toList(growable: false);
  }

  Future<void> sendImmobilizerCommand(String vehicleId, bool cutEngine) async {
    try {
      await _api.post<dynamic>(
        '/vehicles/$vehicleId/relay',
        body: <String, dynamic>{'cut': cutEngine, 'relay': cutEngine ? 1 : 0},
      );
    } catch (_) {
      try {
        await _api.post<dynamic>(
          '/vehicles/$vehicleId/command',
          body: <String, dynamic>{
            'command': cutEngine ? 'engineStop' : 'engineResume',
            'type': cutEngine ? 'relay_off' : 'relay_on',
          },
        );
      } catch (_) {
        await _api.patch<dynamic>(
          '/vehicles/$vehicleId/settings',
          body: <String, dynamic>{'isImmobilized': cutEngine, 'engineCut': cutEngine},
        );
      }
    }
  }

  Future<void> sendAcCommand(String vehicleId, bool turnOffAc) async {
    try {
      await _api.post<dynamic>(
        '/vehicles/$vehicleId/relay2',
        body: <String, dynamic>{'ac': !turnOffAc, 'relay2': turnOffAc ? 1 : 0, 'cutAc': turnOffAc},
      );
    } catch (_) {
      try {
        await _api.post<dynamic>(
          '/vehicles/$vehicleId/command',
          body: <String, dynamic>{
            'command': turnOffAc ? 'acStop' : 'acResume',
            'type': turnOffAc ? 'ac_off' : 'ac_on',
            'relay2': turnOffAc ? 1 : 0,
          },
        );
      } catch (_) {
        await _api.patch<dynamic>(
          '/vehicles/$vehicleId/settings',
          body: <String, dynamic>{'isAcCut': turnOffAc, 'acOff': turnOffAc},
        );
      }
    }
  }

  Future<void> updateSettings(String vehicleId, {
    double? overSpeedLimit,
    double? overspeedDurationAlert,
    double? idleDurationAlert,
    double? stoppageThreshold,
    double? parkingDurationAlert,
    double? movingDurationAlert,
    Map<String, bool>? alertConfig,
    bool? safetyPark,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};
    if (overSpeedLimit != null) body['overSpeedLimit'] = overSpeedLimit;
    if (overspeedDurationAlert != null) body['overspeedDurationAlert'] = overspeedDurationAlert;
    if (idleDurationAlert != null) body['idleDurationAlert'] = idleDurationAlert;
    if (parkingDurationAlert != null) {
      body['parkingDurationAlert'] = parkingDurationAlert;
      body['stoppageThreshold'] = parkingDurationAlert;
    } else if (stoppageThreshold != null) {
      body['stoppageThreshold'] = stoppageThreshold;
    }
    if (movingDurationAlert != null) body['movingDurationAlert'] = movingDurationAlert;
    if (alertConfig != null) body['alertConfig'] = alertConfig;
    if (safetyPark != null) body['safetyPark'] = safetyPark ? 'YES' : 'NO';

    if (body.isEmpty) return;

    await _api.patch<dynamic>('/vehicles/$vehicleId/settings', body: body);
  }

  /// Updates or assigns driver name and phone number for the vehicle.
  Future<void> updateDriver(
    String vehicleId, {
    required String driverName,
    required String driverPhone,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'driverName': driverName,
      'driverPhone': driverPhone,
    };
    try {
      await _api.patch<dynamic>('/vehicles/$vehicleId/settings', body: body);
    } catch (_) {
      try {
        await _api.put<dynamic>('/vehicles/$vehicleId', body: body);
      } catch (_) {
        await _api.patch<dynamic>('/vehicles/$vehicleId', body: body);
      }
    }
  }

  /// Updates vehicle display name and/or odometer reading.
  Future<void> updateVehicleDetails(
    String vehicleId, {
    String? name,
    double? odometer,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};
    if (name != null && name.trim().isNotEmpty) {
      body['name'] = name.trim();
      body['vehicleName'] = name.trim();
    }
    if (odometer != null) {
      body['odometer'] = odometer;
      body['odometerReading'] = odometer;
      body['current_odometer'] = odometer;
    }
    if (body.isEmpty) return;

    try {
      await _api.patch<dynamic>('/vehicles/$vehicleId/settings', body: body);
    } catch (_) {
      try {
        await _api.post<dynamic>('/vehicles/$vehicleId/rename', body: body);
      } catch (_) {
        try {
          await _api.put<dynamic>('/vehicles/$vehicleId', body: body);
        } catch (_) {}
      }
    }
  }

  /// Sets or clears (`null`) the customer's custom display serial number for a vehicle.
  Future<void> setDisplaySerial(String vehicleId, int? serialNo) async {
    await _api.put<dynamic>(
      '/vehicles/$vehicleId/display-serial',
      body: <String, dynamic>{'serialNo': serialNo},
    );
  }
}
