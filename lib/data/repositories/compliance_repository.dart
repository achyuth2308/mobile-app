import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';

/// Full-parity repository for Vehicle Compliance, Fleet Profit, Trips,
/// Drivers, Party Ledger, and Settings.
class ComplianceRepository {
  ComplianceRepository(this._api);

  final ApiClient _api;

  // ── Fleet Cost Dashboard, Vehicles Summary, Analytics & Settings ───────────
  Future<Map<String, dynamic>> getFleetCostDashboard({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/dashboard',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMap(res);
  }

  Future<List<Map<String, dynamic>>> listVehiclesSummary({
    String? vehicleId,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/vehicles-summary',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> saveVehicleProfile(
    String vehicleId,
    Map<String, dynamic> body,
  ) async {
    await _api.put<dynamic>(
      '/vehicle-compliance/vehicles/$vehicleId/profile',
      body: body,
    );
  }

  Future<Map<String, dynamic>> getProfitAnalytics({
    String? vehicleId,
    int months = 6,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/profit-analytics',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
        'months': months,
      },
    );
    return _asMap(res);
  }

  Future<Map<String, dynamic>> getSettings() async {
    final dynamic res = await _api.get<dynamic>('/vehicle-compliance/settings');
    return _asMap(res);
  }

  Future<void> saveSettings(Map<String, dynamic> body) async {
    await _api.put<dynamic>('/vehicle-compliance/settings', body: body);
  }

  Future<Map<String, dynamic>> getLists() async {
    final dynamic res = await _api.get<dynamic>('/vehicle-compliance/lists');
    return _asMap(res);
  }

  Future<void> saveLists(Map<String, dynamic> body) async {
    await _api.put<dynamic>('/vehicle-compliance/lists', body: body);
  }

  Future<List<Map<String, dynamic>>> getVehiclePnL({
    String? vehicleId,
    String? fromDate,
    String? toDate,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/pnl',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
        if (fromDate != null && fromDate.isNotEmpty) 'from_date': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'to_date': toDate,
      },
    );
    return _asMapList(res);
  }

  Future<List<Map<String, dynamic>>> listFixedCosts({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/fixed-costs',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addFixedCost(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/fixed-costs', body: body);
  }

  Future<void> deleteFixedCost(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/fixed-costs/$id');
  }

  // ── Diesel, Service, Tyres, Documents, Expenditures, Revenues ──────────────
  Future<List<Map<String, dynamic>>> listDieselLogs({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/diesel-logs',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addDieselLog(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/diesel-logs', body: body);
  }

  Future<void> deleteDieselLog(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/diesel-logs/$id');
  }

  Future<List<Map<String, dynamic>>> listServiceJobs({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/services',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addServiceJob(
    Map<String, dynamic> body, {
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    await _postWithOptionalFile('/vehicle-compliance/services', body,
        fileBytes: fileBytes, fileName: fileName);
  }

  Future<void> deleteServiceJob(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/services/$id');
  }

  Future<List<Map<String, dynamic>>> listTyres({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/tyres',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addTyre(
    Map<String, dynamic> body, {
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    await _postWithOptionalFile('/vehicle-compliance/tyres', body,
        fileBytes: fileBytes, fileName: fileName);
  }

  Future<void> deleteTyre(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/tyres/$id');
  }

  Future<List<Map<String, dynamic>>> listDocuments({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/documents',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addDocument(
    Map<String, dynamic> body, {
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    await _postWithOptionalFile('/vehicle-compliance/documents', body,
        fileBytes: fileBytes, fileName: fileName);
  }

  Future<void> deleteDocument(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/documents/$id');
  }

  Future<List<Map<String, dynamic>>> listExpenditures({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/expenditures',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addExpenditure(
    Map<String, dynamic> body, {
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    await _postWithOptionalFile('/vehicle-compliance/expenditures', body,
        fileBytes: fileBytes, fileName: fileName);
  }

  Future<void> deleteExpenditure(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/expenditures/$id');
  }

  Future<List<Map<String, dynamic>>> listRevenues({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/revenues',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addRevenue(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/revenues', body: body);
  }

  Future<void> deleteRevenue(dynamic id) async {
    await _api.delete<dynamic>('/vehicle-compliance/revenues/$id');
  }

  // ── Trips, Trip Expenses, Dispatch Bookings & Milestones ───────────────────
  Future<List<Map<String, dynamic>>> listTrips({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/trips',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<Map<String, dynamic>> getTripDashboard({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/trip-dashboard',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMap(res);
  }

  Future<void> addTrip(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/trips', body: body);
  }

  Future<void> updateTrip(dynamic id, Map<String, dynamic> body) async {
    await _api.put<dynamic>('/vehicle-compliance/trips/$id', body: body);
  }

  Future<List<Map<String, dynamic>>> listTripExpenses({String? vehicleId}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/trip-expenses',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addTripExpense(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/trip-expenses', body: body);
  }

  Future<List<Map<String, dynamic>>> listTripMilestones(dynamic tripId) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/trips/$tripId/milestones',
    );
    return _asMapList(res);
  }

  Future<void> addTripMilestone(dynamic tripId, Map<String, dynamic> body) async {
    await _api.post<dynamic>(
      '/vehicle-compliance/trips/$tripId/milestones',
      body: body,
    );
  }

  Future<List<Map<String, dynamic>>> listDispatchBookings({
    String? vehicleId,
  }) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/dispatch-bookings',
      query: <String, dynamic>{
        if (vehicleId != null && vehicleId.isNotEmpty) 'vehicle_id': vehicleId,
      },
    );
    return _asMapList(res);
  }

  Future<void> addDispatchBooking(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/dispatch-bookings', body: body);
  }

  Future<void> convertBookingToTrip(dynamic bookingId) async {
    await _api.post<dynamic>(
      '/vehicle-compliance/dispatch-bookings/$bookingId/convert',
      body: <String, dynamic>{},
    );
  }

  // ── Driver Management (Dashboard, Master, Attendance, Advances, Salaries) ──
  Future<Map<String, dynamic>> getDriverDashboard() async {
    final dynamic res =
        await _api.get<dynamic>('/vehicle-compliance/driver-dashboard');
    return _asMap(res);
  }

  Future<List<Map<String, dynamic>>> listDrivers() async {
    final dynamic res = await _api.get<dynamic>('/vehicle-compliance/drivers');
    return _asMapList(res);
  }

  Future<void> addDriver(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/drivers', body: body);
  }

  Future<List<Map<String, dynamic>>> listAttendance({String? month}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/driver-attendance',
      query: <String, dynamic>{
        if (month != null && month.isNotEmpty) 'month': month,
      },
    );
    return _asMapList(res);
  }

  Future<void> saveAttendance(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/driver-attendance', body: body);
  }

  Future<List<Map<String, dynamic>>> listAdvances() async {
    final dynamic res =
        await _api.get<dynamic>('/vehicle-compliance/driver-advances');
    return _asMapList(res);
  }

  Future<void> addAdvance(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/driver-advances', body: body);
  }

  Future<List<Map<String, dynamic>>> listSalaries({String? month}) async {
    final dynamic res = await _api.get<dynamic>(
      '/vehicle-compliance/driver-salaries',
      query: <String, dynamic>{
        if (month != null && month.isNotEmpty) 'month': month,
      },
    );
    return _asMapList(res);
  }

  Future<void> saveSalary(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/vehicle-compliance/driver-salaries', body: body);
  }

  // ── Party Ledger (Dashboard, Parties, Bills, Receipts) ─────────────────────
  Future<Map<String, dynamic>> getPartyDashboard() async {
    final dynamic res = await _api.get<dynamic>('/party-ledger/dashboard');
    return _asMap(res);
  }

  Future<List<Map<String, dynamic>>> listParties() async {
    final dynamic res = await _api.get<dynamic>('/party-ledger/parties');
    return _asMapList(res);
  }

  Future<void> addParty(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/party-ledger/parties', body: body);
  }

  Future<List<Map<String, dynamic>>> listBills() async {
    final dynamic res = await _api.get<dynamic>('/party-ledger/bills');
    return _asMapList(res);
  }

  Future<void> addBill(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/party-ledger/bills', body: body);
  }

  Future<List<Map<String, dynamic>>> listReceipts() async {
    final dynamic res = await _api.get<dynamic>('/party-ledger/receipts');
    return _asMapList(res);
  }

  Future<void> addReceipt(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/party-ledger/receipts', body: body);
  }

  Future<Map<String, dynamic>> getLedgerSettings() async {
    final dynamic res = await _api.get<dynamic>('/party-ledger/settings');
    return _asMap(res);
  }

  Future<void> saveLedgerSettings(Map<String, dynamic> body) async {
    await _api.put<dynamic>('/party-ledger/settings', body: body);
  }

  Future<void> _postWithOptionalFile(
    String path,
    Map<String, dynamic> body, {
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    if (fileBytes != null && fileBytes.isNotEmpty) {
      final FormData form = FormData.fromMap(<String, dynamic>{
        ...body,
        'file': MultipartFile.fromBytes(
          fileBytes,
          filename: fileName ?? 'receipt.jpg',
        ),
      });
      await _api.raw.post<dynamic>(path, data: form);
    } else {
      await _api.post<dynamic>(path, body: body);
    }
  }

  Map<String, dynamic> _asMap(dynamic res) {
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asMapList(dynamic res) {
    if (res is List) {
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }
}
