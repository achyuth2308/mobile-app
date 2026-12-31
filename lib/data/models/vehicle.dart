import 'dart:math' as math;
import 'package:equatable/equatable.dart';

import '../../core/config/app_config.dart';
import 'json_utils.dart';

/// Derived operational state. Computed client-side from telemetry so the
/// list, map and detail screens never disagree about what a vehicle is doing.
enum VehicleStatus { moving, idle, stopped, offline, noData }

extension VehicleStatusX on VehicleStatus {
  String get key => name;

  String get label => switch (this) {
        VehicleStatus.moving => 'Moving',
        VehicleStatus.idle => 'Idle',
        VehicleStatus.stopped => 'Stopped',
        VehicleStatus.offline => 'No Data',
        VehicleStatus.noData => 'Unreachable',
      };

  String get sinceLabel => switch (this) {
        VehicleStatus.moving => 'Moving',
        VehicleStatus.idle => 'Idle',
        VehicleStatus.stopped => 'Stopped',
        VehicleStatus.offline => 'No Data',
        VehicleStatus.noData => 'Unreachable',
      };

  String get description => switch (this) {
        VehicleStatus.moving => 'Ignition on and in motion',
        VehicleStatus.idle => 'Ignition on, not moving',
        VehicleStatus.stopped => 'Parked, ignition off',
        VehicleStatus.offline => 'No recent data received',
        VehicleStatus.noData => 'Location unavailable and no data received',
      };
}

class Vehicle extends Equatable {
  const Vehicle({
    required this.id,
    required this.name,
    this.registrationNumber = '',
    this.imei = '',
    this.deviceId = '',
    this.orgId = '',
    this.orgName = '',
    this.type = 'car',
    this.driverName,
    this.driverPhone,
    this.latitude,
    this.longitude,
    this.speed = 0,
    this.heading = 0,
    this.ignition = false,
    this.isMoving = false,
    this.odometer,
    this.fuelLevel,
    this.fuelUsed,
    this.batteryLevel,
    this.gsmSignal,
    this.satellites,
    this.address,
    this.lastPacketAt,
    this.statusChangedAt,
    this.expiryDate,
    this.speedLimit,
    this.overspeedDurationAlert,
    this.idleDurationAlert,
    this.todayDistanceKm,
    this.isActive = true,
    this.rawStatus,
    this.raw = const <String, dynamic>{},
    this.isImmobilized = false,
    this.isAcOff = false,
    this.isOnline = true,
    this.estimatedMileage,
  });

  final Map<String, dynamic> raw;
  final String id;
  final String name;
  final String registrationNumber;
  final String imei;
  final String deviceId;
  final String orgId;
  final String orgName;

  /// car | truck | bus | bike | tractor | generator …
  final String type;

  final String? driverName;
  final String? driverPhone;

  // ── Live telemetry ───────────────────────────────────────────────
  final double? latitude;
  final double? longitude;
  final double speed; // km/h
  final double heading; // degrees, 0 = north
  final bool ignition;
  final bool isMoving;
  final double? odometer; // km
  final double? fuelLevel; // %
  final double? fuelUsed; // L consumed
  final double? batteryLevel; // %
  final int? gsmSignal; // 0-5
  final int? satellites;
  final String? address;
  final DateTime? lastPacketAt;
  final DateTime? statusChangedAt;

  // ── Commercial ───────────────────────────────────────────────────
  final DateTime? expiryDate;
  final double? speedLimit;
  final double? overspeedDurationAlert;
  final double? idleDurationAlert;
  final double? todayDistanceKm;
  final bool isActive;

  /// Whatever the server called it, kept for debugging/telemetry parity.
  final String? rawStatus;

  /// Whether the engine is currently cut via relay command.
  final bool isImmobilized;

  /// Whether the AC relay is currently cut/disabled.
  final bool isAcOff;

  /// Whether the vehicle is currently online according to the server.
  final bool isOnline;

  /// Estimated or expected fuel economy in km/L (for non-sensor or calibrated fuel vehicles).
  final double? estimatedMileage;

  static const Set<String> _genericVehicleTypes = <String>{
    '',
    'default',
    'general',
    'vehicle',
    'unknown',
    'other',
    'none',
    'null',
    'undefined',
  };

  static String? _pickSpecificType(
    Map<String, dynamic> map,
    List<String> keys, {
    bool allowGeneric = false,
  }) {
    for (final String k in keys) {
      final dynamic rawVal = map[k];
      if (rawVal == null) continue;
      final String val = rawVal.toString().trim().toLowerCase();
      if (val.isEmpty) continue;
      if (!allowGeneric && _genericVehicleTypes.contains(val)) continue;
      return val;
    }
    return null;
  }

  static String _extractVehicleType(
    Map<String, dynamic> json,
    Map<String, dynamic> jsonAttrs,
    Map<String, dynamic> device,
  ) {
    final Map<String, dynamic> meta = asMap(json, <String>['metadata', 'meta']);
    const List<String> adminTypeKeys = <String>[
      'vehicleType',
      'vehicle_type',
      'vehicleTypeSelect',
      'vehicle_type_select',
    ];
    const List<String> metaTypeKeys = <String>[
      'vehicleType',
      'vehicle_type',
      'vehicleTypeSelect',
      'vehicle_type_select',
      'type',
      'vehicleCategory',
      'vehicle_category',
      'modeOfVehicle',
      'category',
      'icon',
    ];
    const List<String> topTypeKeys = <String>[
      'type',
      'vehicleCategory',
      'vehicle_category',
      'modeOfVehicle',
      'category',
      'icon',
    ];

    return _pickSpecificType(json, adminTypeKeys) ??
        _pickSpecificType(meta, metaTypeKeys) ??
        _pickSpecificType(jsonAttrs, adminTypeKeys) ??
        _pickSpecificType(json, topTypeKeys) ??
        _pickSpecificType(device, <String>[...adminTypeKeys, 'type', 'category']) ??
        _pickSpecificType(json, <String>['model']) ??
        _pickSpecificType(device, <String>['model']) ??
        _pickSpecificType(json, <String>[...adminTypeKeys, 'type'], allowGeneric: true) ??
        'car';
  }

  static bool _hasExplicitVehicleType(Map<String, dynamic> frame) {
    final Map<String, dynamic> meta = asMap(frame, <String>['metadata', 'meta']);
    const List<String> keys = <String>[
      'vehicleType',
      'vehicle_type',
      'vehicleTypeSelect',
      'vehicle_type_select',
      'type',
      'vehicleCategory',
      'vehicle_category',
      'modeOfVehicle',
      'category',
    ];
    return _pickSpecificType(frame, keys) != null ||
        _pickSpecificType(meta, keys) != null;
  }

  String get displayType {
    final String lowerType = type.toLowerCase().trim();
    final String lowerName = name.toLowerCase();

    // 1. Explicitly check type field first and map to available assets
    if (lowerType == 'bus' ||
        lowerType == 'coach' ||
        lowerType == 'school_bus' ||
        lowerType == 'minibus' ||
        lowerType == 'mini_bus') {
      return 'bus';
    }
    if (lowerType == 'car' || lowerType == 'taxi' || lowerType == 'cab') {
      return 'car';
    }
    if (lowerType == 'generator' ||
        lowerType == 'genset' ||
        lowerType == 'dg_set' ||
        lowerType == 'dgset') {
      return 'generator';
    }
    if (lowerType == 'ambulance') {
      return 'ambulance';
    }
    if (lowerType == 'auto' ||
        lowerType == 'rickshaw' ||
        lowerType == 'autorickshaw' ||
        lowerType == 'tuk-tuk' ||
        lowerType == 'tuktuk' ||
        lowerType == 'three-wheeler' ||
        lowerType == '3-wheeler') {
      return 'auto';
    }
    if (lowerType == 'borewell' ||
        lowerType == 'drilling' ||
        lowerType == 'drilling_rig' ||
        lowerType == 'rig') {
      return 'borewell';
    }
    if (lowerType == 'crane' ||
        lowerType == 'crawler_crane' ||
        lowerType == 'mobile_crane') {
      return 'crane';
    }
    if (lowerType == 'tipper' || lowerType == 'dumper' || lowerType == 'hyva') {
      return 'tipper';
    }
    if (lowerType == 'hitachi' ||
        lowerType == 'excavator' ||
        lowerType == 'poclain') {
      return 'hitachi';
    }
    if (lowerType == 'jcb' || lowerType == 'backhoe') {
      return 'jcb';
    }
    if (lowerType == 'tractor' || lowerType == 'harvester') {
      return 'tractor';
    }
    if (lowerType == 'scooter' ||
        lowerType == 'scooty' ||
        lowerType == 'vespa' ||
        lowerType == 'activa' ||
        lowerType == 'moped') {
      return 'scooter';
    }
    if (lowerType == 'bike' ||
        lowerType == 'motorcycle' ||
        lowerType == 'motorbike' ||
        lowerType == 'two-wheeler' ||
        lowerType == 'two_wheeler') {
      return 'bike';
    }
    if (lowerType == 'lorry' ||
        lowerType == 'cargo_lorry' ||
        lowerType == 'indian_lorry' ||
        lowerType == 'indian_truck' ||
        lowerType == 'multiaxle' ||
        lowerType == 'multi-axle' ||
        lowerType == '12_wheeler' ||
        lowerType == '10_wheeler' ||
        lowerType == '14_wheeler' ||
        lowerType == '16_wheeler') {
      return 'lorry';
    }
    if (lowerType == 'tanker' ||
        lowerType == 'fuel_tanker' ||
        lowerType == 'oil_tanker' ||
        lowerType == 'water_tanker' ||
        lowerType == 'bowser') {
      return 'tanker';
    }
    if (lowerType == 'truck' ||
        lowerType == 'trailer' ||
        lowerType == 'container' ||
        lowerType == 'cargo_truck' ||
        lowerType == 'heavy_truck') {
      return 'truck';
    }

    // 1b. Normalized keyword matches on admin-saved labels (e.g. "Heavy Truck",
    // "Mining Tipper", "DG Set", "Two Wheeler", "SUV", "Van").
    if (lowerType.isNotEmpty && !_genericVehicleTypes.contains(lowerType)) {
      if (lowerType.contains('ambulance')) return 'ambulance';
      if (lowerType.contains('generator') ||
          lowerType.contains('genset') ||
          lowerType.contains('dg set') ||
          lowerType.contains('dg_set') ||
          lowerType.contains('dgset')) {
        return 'generator';
      }
      if (lowerType.contains('borewell') ||
          lowerType.contains('drilling') ||
          lowerType.contains('rig')) {
        return 'borewell';
      }
      if (lowerType.contains('crane')) return 'crane';
      if (lowerType.contains('tipper') ||
          lowerType.contains('dumper') ||
          lowerType.contains('hyva')) {
        return 'tipper';
      }
      if (lowerType.contains('hitachi') ||
          lowerType.contains('excavator') ||
          lowerType.contains('poclain')) {
        return 'hitachi';
      }
      if (lowerType.contains('jcb') ||
          lowerType.contains('backhoe') ||
          lowerType.contains('loader') ||
          lowerType.contains('dozer') ||
          lowerType.contains('earthmover') ||
          lowerType.contains('grader') ||
          lowerType.contains('roller')) {
        return 'jcb';
      }
      if (lowerType.contains('tractor') || lowerType.contains('harvester')) {
        return 'tractor';
      }
      if (lowerType.contains('rickshaw') ||
          lowerType.contains('tuktuk') ||
          lowerType.contains('tuk-tuk') ||
          lowerType.contains('3-wheeler') ||
          lowerType.contains('3 wheeler') ||
          lowerType.contains('three-wheeler') ||
          lowerType.contains('three wheeler') ||
          RegExp(r'\bauto\b').hasMatch(lowerType)) {
        return 'auto';
      }
      if (lowerType.contains('scooter') ||
          lowerType.contains('scooty') ||
          lowerType.contains('vespa') ||
          lowerType.contains('activa') ||
          lowerType.contains('moped')) {
        return 'scooter';
      }
      if (lowerType.contains('bike') ||
          lowerType.contains('motorcycle') ||
          lowerType.contains('two-wheeler') ||
          lowerType.contains('two wheeler') ||
          lowerType.contains('2-wheeler') ||
          lowerType.contains('2 wheeler')) {
        return 'bike';
      }
      if (RegExp(r'\bbus\b').hasMatch(lowerType) ||
          lowerType.contains('minibus') ||
          lowerType.contains('mini_bus') ||
          lowerType.contains('coach') ||
          lowerType.contains('traveller') ||
          lowerType.contains('traveler')) {
        return 'bus';
      }
      if (lowerType.contains('lorry') ||
          lowerType.contains('multiaxle') ||
          lowerType.contains('multi-axle') ||
          lowerType.contains('wheeler')) {
        return 'lorry';
      }
      if (lowerType.contains('tanker') || lowerType.contains('bowser')) {
        return 'tanker';
      }
      if (lowerType.contains('truck') ||
          lowerType.contains('trailer') ||
          lowerType.contains('container') ||
          lowerType.contains('pickup') ||
          lowerType.contains('pick-up') ||
          lowerType.contains('cargo') ||
          lowerType.contains('hgv') ||
          lowerType.contains('lcv') ||
          lowerType.contains('hcv') ||
          lowerType.contains('tempo') ||
          lowerType.contains('goods')) {
        return 'truck';
      }
      if (RegExp(r'\bcar\b').hasMatch(lowerType) ||
          lowerType.contains('taxi') ||
          lowerType.contains('cab') ||
          lowerType.contains('suv') ||
          lowerType.contains('sedan') ||
          lowerType.contains('hatchback') ||
          lowerType.contains('jeep') ||
          lowerType.contains('mpv') ||
          RegExp(r'\bvan\b').hasMatch(lowerType) ||
          lowerType.contains('minivan')) {
        return 'car';
      }
      if (lowerType.contains('bull')) {
        return 'bull';
      }
    }

    // 2. Next, check name clues if type is generic/empty
    if (lowerName.contains('bull')) return 'bull';
    if (RegExp(r'\bbus\b').hasMatch(lowerName)) return 'bus';
    if (lowerName.contains('generator') ||
        lowerName.contains('genset') ||
        lowerName.contains('dg set') ||
        lowerName.contains('dgset') ||
        lowerName.contains('dg_set')) {
      return 'generator';
    }
    if (lowerName.contains('ambulance')) return 'ambulance';
    if (lowerName.contains('rickshaw') ||
        lowerName.contains('auto ') ||
        lowerName.contains(' auto') ||
        lowerName.startsWith('auto') ||
        lowerName.endsWith('auto') ||
        lowerName.contains('tuktuk') ||
        lowerName.contains('tuk-tuk') ||
        lowerName.contains('three-wheeler') ||
        lowerName.contains('3-wheeler')) {
      return 'auto';
    }
    if (lowerName.contains('borewell') ||
        lowerName.contains('drilling') ||
        lowerName.contains(' rig')) {
      return 'borewell';
    }
    if (lowerName.contains('crane')) return 'crane';
    if (lowerName.contains('tipper')) return 'tipper';
    if (lowerName.contains('hitachi') ||
        lowerName.contains('excavator') ||
        lowerName.contains('poclain')) {
      return 'hitachi';
    }
    if (lowerName.contains('jcb') || lowerName.contains('backhoe')) {
      return 'jcb';
    }
    if (lowerName.contains('tractor')) return 'tractor';
    if (lowerName.contains('car')) return 'car';
    if (lowerName.contains('scooter') ||
        lowerName.contains('scooty') ||
        lowerName.contains('vespa') ||
        lowerName.contains('activa') ||
        lowerName.contains('scoot')) {
      return 'scooter';
    }
    if (lowerName.contains('bike') ||
        lowerName.contains('motorcycle') ||
        lowerName.contains('motor')) {
      return 'bike';
    }
    if (lowerName.contains('tanker') || lowerName.contains('bowser')) {
      return 'tanker';
    }
    if (lowerName.contains('lorry')) return 'lorry';
    if (lowerName.contains('truck') ||
        lowerName.contains('dumper')) {
      return 'truck';
    }

    // 3. Fallback to truck if type is completely unknown or empty
    return 'truck';
  }

  /// Resolves the state-specific asset image path (e.g. truck_moving.png, truck_idle.png,
  /// truck_stopped.png), matching the vehicle's live operating state.
  String get statusAssetPath {
    final String base = displayType;
    switch (status) {
      case VehicleStatus.moving:
        return 'assets/images/vehicles/${base}_moving.png';
      case VehicleStatus.idle:
        return 'assets/images/vehicles/${base}_idle.png';
      case VehicleStatus.stopped:
        return 'assets/images/vehicles/${base}_stopped.png';
      case VehicleStatus.offline:
        return 'assets/images/vehicles/${base}_offline.png';
      case VehicleStatus.noData:
        return 'assets/images/vehicles/${base}_unreachable.png';
    }
  }

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      !(latitude == 0 && longitude == 0);

  /// True only if this individual vehicle has physical fuel monitoring hardware/calibration configured.
  /// For customers without physical fuel sensors, strictly returns false so NO sensor fuel metrics or reports are displayed.
  bool get hasFuel {
    return hasHardwareFuelSensor;
  }

  /// True if vehicle belongs to the Manual Fuel account, or is explicitly configured for non-sensor monitoring.
  bool get _matchesManualFuelOrNonSensor {
    // 1. Explicit per-vehicle check: vehicle name, plate, or identifier
    final String n = name.trim().toLowerCase();
    final String d = displayName.trim().toLowerCase();
    for (final String s in [n, d]) {
      if (s.startsWith('mfuel') ||
          s.contains('manualfuel') ||
          s.contains('manual_fuel') ||
          s.contains('manual fuel') ||
          s.contains('non-sensor') ||
          s.contains('nonsensor')) {
        return true;
      }
    }

    // 2. Explicit per-vehicle metadata non-sensor configuration
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      if (meta['isNonSensor'] == true ||
          meta['isNonSensor'] == 'YES' ||
          meta['isNonSensor'] == 'true' ||
          meta['manualFuel'] == true ||
          meta['hasManualFuel'] == true ||
          meta['hasManualFuelSetup'] == true ||
          meta['hasInitialFuel'] == true ||
          meta['manualFuelInitial'] == true) {
        return true;
      }

      final String ft = (meta['fuelType'] ?? meta['fuel_type'] ?? '').toString().toLowerCase();
      if (ft.contains('non') || ft.contains('manual')) {
        return true;
      }
    }

    if (raw['isNonSensor'] == true ||
        raw['isNonSensor'] == 'YES' ||
        raw['isNonSensor'] == 'true' ||
        raw['manualFuel'] == true ||
        raw['hasManualFuel'] == true ||
        raw['manualFuelSetup'] == true ||
        raw['initialSetup'] == true ||
        raw['hasInitialFuel'] == true) {
      return true;
    }

    // 3. Check vehicle group assignments for Manual Fuel groups
    for (final String g in groupNames) {
      final String gl = g.trim().toLowerCase();
      if (gl.contains('manual fuel') ||
          gl.contains('manualfuel') ||
          gl.contains('non-sensor') ||
          gl.contains('nonsensor')) {
        return true;
      }
    }

    // 4. Explicit check against Manual Fuel account / organization
    final String o = orgName.trim().toLowerCase();
    if (o.contains('manual fuel') ||
        o.contains('manualfuel') ||
        o.contains('non-sensor') ||
        o.contains('nonsensor')) {
      return true;
    }

    return false;
  }

  /// True only if this vehicle is equipped with a physical hardware fuel sensor (BLE, Analog, Ultrasonic, etc.).
  /// Strictly mirrors web portal's hasVehicleFuelCapability logic:
  /// - Non-sensor manual vehicles return false.
  /// - Dedicated testing organization (FUELTESTING) vehicles return true.
  /// - Vehicles explicitly carrying 'FUEL' in their plate or name return true.
  /// - Vehicles with physical sensor serial numbers, calibration tables, tank sizes, or hardware flags return true.
  /// - Pure VLTD / GPS trackers without physical sensors return false.
  bool get hasHardwareFuelSensor {
    if (_matchesManualFuelOrNonSensor) return false;

    // 1. Explicit negative configuration
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      if (meta['hasFuelSensor'] == false ||
          meta['hasFuelSensor'] == 'NO' ||
          meta['hasFuelSensor'] == 'false' ||
          meta['fuelSensor'] == false ||
          meta['fuelSensor'] == 'NO' ||
          meta['fuelSensor'] == 'false') {
        return false;
      }
    }
    if (raw['hasFuelSensor'] == false || raw['fuelSensor'] == false) return false;

    // Only the sensor setup counts, never the vehicle name, plate or organisation.
    // 2. Physical hardware sensor metadata
    if (meta is Map) {
      if (meta['hasFuelSensor'] == true ||
          meta['hasFuelSensor'] == 'YES' ||
          meta['hasFuelSensor'] == 'true' ||
          meta['fuelSensor'] == true ||
          meta['fuelSensor'] == 'YES' ||
          meta['fuelSensor'] == 'true') {
        return true;
      }

      final String sensorNo = (meta['sensorNo'] ?? meta['sensor_no'] ?? meta['fuelSensorNo'] ?? '').toString().trim();
      if (sensorNo.isNotEmpty && sensorNo != '0' && sensorNo.toLowerCase() != 'none') {
        return true;
      }

      final dynamic cal = meta['fuelCalibration'] ?? meta['calibrationPoints'] ?? meta['fuel'];
      if (cal is Map && cal.isNotEmpty) {
        if (cal['calibrationPoints'] != null || cal['points'] != null || cal['tanks'] != null || cal['calibration'] != null) {
          return true;
        }
      }

      final double? tank = double.tryParse((meta['tankSize'] ?? meta['tank_size'] ?? meta['tankCapacity'] ?? '').toString());
      if (tank != null && tank > 0) return true;

      final String ft = (meta['fuelType'] ?? meta['fuel_type'] ?? '').toString().toLowerCase();
      if (ft.contains('ble') || ft.contains('analog') || ft.contains('ultrasonic') || ft.contains('rod') || ft.contains('capacitive')) {
        return true;
      }
    }

    if (raw['hasFuelSensor'] == false || raw['fuelSensor'] == false) return false;
    if (raw['hasFuelSensor'] == true || raw['fuelSensor'] == true) return true;

    final dynamic rawCal = raw['fuelCalibration'] ?? raw['calibrationPoints'];
    if (rawCal is List && rawCal.isNotEmpty) return true;
    if (rawCal is Map && rawCal.isNotEmpty) return true;

    // Default for pure VLTD / GPS tracker without physical sensor:
    return false;
  }

  /// True if non-sensor vehicle has had its initial manual fuel setup configured
  /// (e.g. initial tank level entered in Manual Fuel Entry).
  bool get hasInitialFuelSetup {
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      if (meta['hasInitialFuel'] == true ||
          meta['hasInitialFuel'] == 'YES' ||
          meta['initialSetup'] == true ||
          meta['initial_setup'] == true ||
          meta['hasManualFuelSetup'] == true ||
          meta['manualFuelInitial'] == true ||
          meta['manualInitialSetup'] == true ||
          meta['has_initial_entry'] == true ||
          meta['hasInitialEntry'] == true) {
        return true;
      }
      final dynamic initFuel = meta['initialFuel'] ?? meta['initial_fuel'] ?? meta['manualInitialFuel'];
      if (initFuel != null) {
        final double? f = double.tryParse(initFuel.toString());
        if (f != null && f > 0) return true;
      }
    }

    if (raw['hasInitialFuel'] == true ||
        raw['has_initial_entry'] == true ||
        raw['hasInitialEntry'] == true ||
        raw['initialSetup'] == true ||
        raw['initial_setup'] == true ||
        raw['manualFuelSetup'] == true) {
      return true;
    }

    return false;
  }

  /// Custom per-user display serial number (1, 2, 3...) synced with web portal.
  int? get displaySerial {
    final dynamic v = raw['display_serial'] ?? raw['displaySerial'];
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  /// True if this vehicle is explicitly configured for non-sensor / manual fuel monitoring.
  bool get isNonSensorFuel {
    return !hasHardwareFuelSensor &&
        (_matchesManualFuelOrNonSensor || hasInitialFuelSetup);
  }

  /// Effective estimated or expected fuel mileage in km/L.
  double? get effectiveEstimatedMileage {
    if (estimatedMileage != null && estimatedMileage! > 0) {
      return estimatedMileage;
    }
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      final dynamic m = meta['expectedMileage'] ??
          meta['expected_mileage'] ??
          meta['estimatedMileage'] ??
          meta['estimated_mileage'] ??
          meta['mileage'] ??
          meta['avgMileage'] ??
          meta['avg_mileage'] ??
          meta['kmpl'] ??
          meta['fuelEconomy'];
      if (m != null) {
        final double? val = double.tryParse(m.toString());
        if (val != null && val > 0) return val;
      }
    }
    final dynamic directM = raw['expectedMileage'] ??
        raw['expected_mileage'] ??
        raw['estimatedMileage'] ??
        raw['estimated_mileage'] ??
        raw['targetMileage'] ??
        raw['avgMileage'] ??
        raw['avg_mileage'] ??
        raw['kmpl'] ??
        raw['fuelEconomy'];
    if (directM != null) {
      final double? val = double.tryParse(directM.toString());
      if (val != null && val > 0) return val;
    }

    // Dynamic calculation fallback: todayDistanceKm / fuelUsed (if both valid and realistic)
    if (todayDistanceKm != null &&
        todayDistanceKm! > 0 &&
        fuelUsed != null &&
        fuelUsed! > 0) {
      final double calc = todayDistanceKm! / fuelUsed!;
      if (calc >= 0.5 && calc <= 80.0) {
        return calc;
      }
    }
    return null;
  }

  /// Effective fuel used in Litres.
  /// Uses reported telemetry consumption if positive, or dynamically calculates
  /// from today's tracked GPS distance and configured mileage.
  double? get effectiveFuelUsed {
    final double? manualConsumed = asDoubleOrNull(raw, const <String>[
      'manual_fuel_consumed',
      'manualFuelConsumed',
      'total_fuel_consumed',
      'totalFuelConsumed',
    ]);
    if (manualConsumed != null && manualConsumed > 0) return manualConsumed;

    if (fuelUsed != null && fuelUsed! > 0) {
      return fuelUsed;
    }
    if (todayDistanceKm != null && todayDistanceKm! > 0) {
      final double mileage = effectiveEstimatedMileage ?? 16.0;
      if (mileage > 0) {
        final double calculated = todayDistanceKm! / mileage;
        return double.tryParse(calculated.toStringAsFixed(1));
      }
    }
    return fuelUsed ?? manualConsumed;
  }

  /// Effective estimated driving range in KM.
  /// First checks reported telemetry range, then calculates from fuel in tank * mileage.
  double? get effectiveEstimatedRange {
    final double? manualRange = asDoubleOrNull(raw, const <String>[
      'manual_estimated_range',
      'manualEstimatedRange',
      'estimated_range_km',
      'estimatedRangeKm',
      'range_km',
      'rangeKm',
      'range',
    ]);
    if (manualRange != null && manualRange > 0) return manualRange;

    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      final double? metaRange = asDoubleOrNull(Map<String, dynamic>.from(meta), const <String>[
        'manual_estimated_range',
        'manualEstimatedRange',
        'estimated_range_km',
        'estimatedRangeKm',
        'range_km',
        'range',
      ]);
      if (metaRange != null && metaRange > 0) return metaRange;
    }

    final double? f = fuelLevel ?? effectiveFuelValue;
    if (f != null && f > 0) {
      final double mileage = effectiveEstimatedMileage ?? 16.0;
      return double.tryParse((f * mileage).toStringAsFixed(1));
    }
    return null;
  }

  /// Whether the fuel metric in UI cards should display as 'Fuel' (tank level).
  /// Strictly true ONLY if the vehicle has a physical fuel sensor OR has configured non-sensor initial fuel setup.
  /// For all other non-sensor vehicles, fuel telemetry represents consumption and should display as 'Fuel Used'.
  bool get shouldDisplayAsFuelLevel => hasHardwareFuelSensor || hasInitialFuelSetup;

  /// Label for the fuel metric: 'Fuel' for sensor/initialized vehicles, 'Fuel Used' for non-sensor vehicles.
  String get fuelDisplayLabel => shouldDisplayAsFuelLevel ? 'Fuel' : 'Fuel Used';

  /// Value for the fuel metric in liters.
  double? get effectiveFuelValue {
    if (shouldDisplayAsFuelLevel) {
      return fuelLevel;
    }
    return fuelUsed ?? fuelLevel;
  }

  /// True if this asset is a stationary Diesel Generator / Genset.
  bool get isGenerator =>
      displayType == 'generator' ||
      type.toLowerCase().trim() == 'generator' ||
      type.toLowerCase().trim() == 'genset';

  /// Human-friendly operating status label (e.g. "Moving", "Idle", "Stopped", "No Data", "Unreachable").
  String get effectiveStatusLabel => status.label;

  /// True if Safety Parking (Theft Alarm) is armed for this vehicle.
  bool get isSafetyParkActive {
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      final dynamic sp = meta['safetyPark'] ?? meta['safety_park'];
      return sp == 'YES' || sp == true;
    }
    final dynamic sp = raw['safetyPark'] ?? raw['safety_park'];
    return sp == 'YES' || sp == true;
  }

  /// True only if this vehicle is registered or operating in Tamil Nadu (e.g. TN plate).
  /// Fitment certificates are strictly reserved for Tamil Nadu vehicles.
  bool get isTamilNadu {
    // 1. Direct registration number check (e.g. TN38AB1234, TN-01-1234)
    final String reg = registrationNumber.trim().toUpperCase();
    if (reg.isNotEmpty) {
      final String cleanReg = reg.replaceAll(RegExp(r'[\s\-_]+'), '');
      if (cleanReg.startsWith('TN')) return true;
      if (RegExp(r'\bTN[\s\-_]*[0-9]{1,2}', caseSensitive: false).hasMatch(reg)) return true;
    }

    // 2. Name / Display label check (e.g. "TN 38 BK 1234" or "DURGESH_TN01AD9169")
    final String n = name.trim().toUpperCase();
    if (n.isNotEmpty) {
      final String cleanName = n.replaceAll(RegExp(r'[\s\-_]+'), '');
      if (cleanName.startsWith('TN')) return true;
      if (RegExp(r'TN[0-9]{1,2}', caseSensitive: false).hasMatch(cleanName)) return true;
    }

    // 3. Metadata attributes check (state, districtState, certFormat)
    final dynamic meta = raw['metadata'];
    if (meta is Map) {
      final String state = (meta['state'] ??
              meta['districtState'] ??
              meta['stateName'] ??
              meta['rtoState'] ??
              meta['rto_state'] ??
              '')
          .toString()
          .toLowerCase()
          .trim();
      if (state.contains('tamil') || state.contains('tamilnadu') || state == 'tn') {
        return true;
      }
      if (meta['certFormat'] == 'tamilnadu_mining') {
        return true;
      }
    }

    final dynamic rawState = raw['state'] ?? raw['districtState'] ?? raw['stateName'];
    if (rawState != null) {
      final String s = rawState.toString().toLowerCase().trim();
      if (s.contains('tamil') || s.contains('tamilnadu') || s == 'tn') return true;
    }

    return false;
  }

  /// Returns a copy of this vehicle with Safety Parking updated.
  Vehicle withSafetyPark(bool armed) {
    final Map<String, dynamic> newRaw = Map<String, dynamic>.from(raw);
    final Map<String, dynamic> newMeta = (newRaw['metadata'] is Map)
        ? Map<String, dynamic>.from(newRaw['metadata'] as Map)
        : <String, dynamic>{};
    newMeta['safetyPark'] = armed ? 'YES' : 'NO';
    newRaw['metadata'] = newMeta;
    newRaw['safetyPark'] = armed ? 'YES' : 'NO';

    return Vehicle(
      id: id,
      name: name,
      registrationNumber: registrationNumber,
      imei: imei,
      deviceId: deviceId,
      orgId: orgId,
      orgName: orgName,
      type: type,
      driverName: driverName,
      driverPhone: driverPhone,
      latitude: latitude,
      longitude: longitude,
      speed: speed,
      heading: heading,
      ignition: ignition,
      isMoving: isMoving,
      odometer: odometer,
      fuelLevel: fuelLevel,
      batteryLevel: batteryLevel,
      gsmSignal: gsmSignal,
      satellites: satellites,
      address: address,
      lastPacketAt: lastPacketAt,
      statusChangedAt: statusChangedAt,
      expiryDate: expiryDate,
      speedLimit: speedLimit,
      overspeedDurationAlert: overspeedDurationAlert,
      idleDurationAlert: idleDurationAlert,
      todayDistanceKm: todayDistanceKm,
      isActive: isActive,
      rawStatus: rawStatus,
      raw: newRaw,
      isImmobilized: isImmobilized,
      isOnline: isOnline,
    );
  }

  /// True for bike / scooter / motorcycle type vehicles.
  /// Two-wheelers typically power their GPS tracker off the bike battery,

  // ── Groups & Multi-Group Assignment ──────────────────────────────
  /// Returns all group names assigned to this vehicle (supports multiple groups).
  List<String> get groupNames {
    final Set<String> names = <String>{};

    // 1. From raw['groups'] array of group objects: [{"id": "...", "name": "..."}]
    final dynamic groupsList = raw['groups'];
    if (groupsList is List) {
      for (final dynamic item in groupsList) {
        if (item is Map && item['name'] != null) {
          final String n = item['name'].toString().trim();
          if (n.isNotEmpty) names.add(n);
        }
      }
    }

    // 2. From raw['group_name'] comma-separated string (e.g. "Mining, Logistics")
    final dynamic gn = raw['group_name'] ?? raw['groupName'];
    if (gn is String && gn.trim().isNotEmpty) {
      for (final String part in gn.split(',')) {
        final String trimmed = part.trim();
        if (trimmed.isNotEmpty) names.add(trimmed);
      }
    }

    // 3. Fallback to raw['group'] or raw['vehicleGroup']
    final dynamic g = raw['group'] ?? raw['vehicleGroup'];
    if (g is String && g.trim().isNotEmpty) {
      names.add(g.trim());
    } else if (g is Map && g['name'] != null) {
      names.add(g['name'].toString().trim());
    }

    return names.toList();
  }

  /// Returns all group IDs assigned to this vehicle.
  List<String> get groupIds {
    final Set<String> ids = <String>{};
    final dynamic groupsList = raw['groups'];
    if (groupsList is List) {
      for (final dynamic item in groupsList) {
        if (item is Map && item['id'] != null) {
          final String idStr = item['id'].toString().trim();
          if (idStr.isNotEmpty) ids.add(idStr);
        }
      }
    }
    final dynamic gid = raw['group_id'] ?? raw['groupId'];
    if (gid != null && gid.toString().trim().isNotEmpty) {
      ids.add(gid.toString().trim());
    }
    return ids.toList();
  }

  /// Primary or combined group display label (e.g. "MINES TAMILNADU" or "Mining, Logistics").
  String get displayGroupName {
    final List<String> names = groupNames;
    return names.isEmpty ? '' : names.join(', ');
  }

  /// True if this vehicle belongs to the given group (by group ID, group Name, or '__unassigned__').
  bool belongsToGroup(String groupQuery) {
    if (groupQuery.isEmpty || groupQuery.toLowerCase() == 'all') return true;
    final String q = groupQuery.trim().toLowerCase();

    if (groupQuery == '__unassigned__') {
      return groupNames.isEmpty && groupIds.isEmpty;
    }

    // Match by ID
    for (final String id in groupIds) {
      if (id.toLowerCase() == q) return true;
    }

    // Match by Name
    for (final String name in groupNames) {
      if (name.toLowerCase() == q) return true;
    }

    return false;
  }
  /// so when the bike stops the device goes offline immediately. We treat
  /// them as Parked (stopped) rather than Offline when the last known
  /// data shows a standstill.
  bool get isTwoWheeler {
    final String t = type.toLowerCase().trim();
    return t == 'bike' ||
        t == 'motorcycle' ||
        t == 'scooter' ||
        t == 'scooty' ||
        t == 'two-wheeler' ||
        t == 'two_wheeler' ||
        t == 'moped' ||
        t == 'ebike' ||
        t == 'e-bike';
  }

  Duration? get sinceLastPacket =>
      lastPacketAt == null ? null : DateTime.now().difference(lastPacketAt!);

  /// Single source of truth for status across the app.
  VehicleStatus get status {
    // 0. Vehicles with no packet or unavailable location are classified as No Data.
    if (lastPacketAt == null || !hasLocation) {
      return VehicleStatus.noData;
    }

    final Duration? age = sinceLastPacket;

    // ── NO DATA RULE ─────────────────────────────────────────────
    // When telemetry is NOT coming from the device, keep the vehicle
    // in its exact SAME STATE (Moving, Idle, Parked) until the elapsed
    // time exceeds the user's selected threshold (default: 30 min, or 1h/3h/6h/12h/24h).
    //
    // Only after the threshold duration has fully elapsed without any
    // packets arriving from the device, transition to 'offline' (No Data).
    if (age != null && age > AppConfig.offlineThreshold) {
      return VehicleStatus.offline;
    }

    // 2. If the server explicitly provided a status and it's NOT stale, trust it
    // so the mobile app stays in perfect sync with the web dashboard.
    if (rawStatus != null) {
      final String rs = rawStatus!.toLowerCase().trim();
      if (rs == 'moving' ||
          rs == 'running' ||
          rs == 'driving' ||
          rs == 'active' ||
          rs == 'run' ||
          rs == 'in transit' ||
          rs == 'in_transit' ||
          rs == 'on trip' ||
          rs == 'on_trip' ||
          rs == 'trip' ||
          rs == 'motion') {
        return VehicleStatus.moving;
      }
      if (rs == 'idle' ||
          rs == 'idling' ||
          rs == 'stop_idle' ||
          rs == 'parked_idle') {
        return VehicleStatus.idle;
      }
      if (rs == 'stopped' || rs == 'parked' || rs == 'stop') {
        return VehicleStatus.stopped;
      }
      if (rs == 'offline' || rs == 'disconnected' || rs == 'inactive') {
        return VehicleStatus.offline;
      }
    }

    // 1. If ignition is ON and speed > 2.0 km/h, it is MOVING / RUNNING.
    // When ignition is OFF, GPS drift speed must never show Moving.
    if (ignition && speed > 2.0) return VehicleStatus.moving;

    // 2. If stationary (or <= 2.0 km/h) and ignition is ON, it is IDLE.
    if (ignition) return VehicleStatus.idle;

    // 3. Ignition OFF -> always PARKED (stopped).
    return VehicleStatus.stopped;
  }

  bool get isOverspeeding {
    final double limit = speedLimit ?? AppConfig.overspeedDefaultKph;
    return speed > limit;
  }

  DateTime? get resolvedExpiryDate {
    if (expiryDate != null) return expiryDate;
    // Dynamic scan in raw map for any field containing 'expir', 'valid', or 'renew'
    for (final MapEntry<String, dynamic> e in raw.entries) {
      final String k = e.key.toLowerCase();
      if (k.contains('expir') || k.contains('valid') || k.contains('renew')) {
        final DateTime? d = asDate(<String, dynamic>{'d': e.value}, <String>['d']);
        if (d != null) return d;
      }
    }
    if (raw['attributes'] is Map) {
      final Map<String, dynamic> attrs =
          Map<String, dynamic>.from(raw['attributes'] as Map);
      for (final MapEntry<String, dynamic> e in attrs.entries) {
        final String k = e.key.toLowerCase();
        if (k.contains('expir') || k.contains('valid') || k.contains('renew')) {
          final DateTime? d = asDate(<String, dynamic>{'d': e.value}, <String>['d']);
          if (d != null) return d;
        }
      }
    }
    if (raw['device'] is Map) {
      final Map<String, dynamic> dev =
          Map<String, dynamic>.from(raw['device'] as Map);
      for (final MapEntry<String, dynamic> e in dev.entries) {
        final String k = e.key.toLowerCase();
        if (k.contains('expir') || k.contains('valid') || k.contains('renew')) {
          final DateTime? d = asDate(<String, dynamic>{'d': e.value}, <String>['d']);
          if (d != null) return d;
        }
      }
    }
    return null;
  }

  int? get daysToExpiry {
    final DateTime? expDate = resolvedExpiryDate;
    if (expDate == null) return null;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime exp =
        DateTime(expDate.year, expDate.month, expDate.day);
    return exp.difference(today).inDays;
  }

  bool get isExpiringSoon {
    final int? d = daysToExpiry;
    return d != null && d <= 30;
  }

  bool get isExpired {
    final int? d = daysToExpiry;
    return d != null && d < 0;
  }

  /// Best human label — plate first, it is what drivers/owners say out loud.
  String get displayName {
    if (registrationNumber.trim().isNotEmpty) return registrationNumber.trim();
    if (name.trim().isNotEmpty) return name.trim();
    return 'Vehicle ${id.length > 6 ? id.substring(0, 6) : id}';
  }

  String get plateNumber => registrationNumber;
  String get plate => registrationNumber;

  String get secondaryLabel {
    if (registrationNumber.trim().isNotEmpty &&
        name.trim().isNotEmpty &&
        name.trim() != registrationNumber.trim()) {
      return name.trim();
    }
    if (driverName != null && driverName!.trim().isNotEmpty) {
      return driverName!.trim();
    }
    return imei.isNotEmpty ? 'IMEI $imei' : type.toUpperCase();
  }

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    // Position may be nested under several shapes.
    final Map<String, dynamic> pos = <String, dynamic>{
      ...asMap(json, <String>[
        'lastLocation',
        'location',
        'position',
        'lastPosition',
        'latestLocation',
        'gps',
      ]),
    };
    final Map<String, dynamic> src = pos.isEmpty ? json : pos;

    // GeoJSON: { type: 'Point', coordinates: [lng, lat] }
    double? lat = asDoubleOrNull(src, <String>['latitude', 'lat', 'Lat', 'y']);
    double? lng =
        asDoubleOrNull(src, <String>['longitude', 'lng', 'lon', 'Lng', 'x']);

    if ((lat == null || lng == null) && src['coordinates'] is List) {
      final List<dynamic> c = src['coordinates'] as List<dynamic>;
      if (c.length >= 2) {
        lng = toDouble(c[0]);
        lat = toDouble(c[1]);
      }
    }
    if (lat == null || lng == null) {
      lat ??= asDoubleOrNull(json, <String>['latitude', 'lat']);
      lng ??= asDoubleOrNull(json, <String>['longitude', 'lng', 'lon']);
    }

    final Map<String, dynamic> srcAttrs =
        asMap(src, <String>['attributes', 'params', 'attr', 'io']);
    final Map<String, dynamic> jsonAttrs =
        asMap(json, <String>['attributes', 'params', 'attr', 'io', 'metadata', 'state', 'latest_state', 'latestState', 'vehicle_latest_state']);
    final Map<String, dynamic> device =
        asMap(json, <String>['device', 'tracker', 'gpsDevice']);
    final Map<String, dynamic> deviceAttrs =
        asMap(device, <String>['attributes', 'params', 'attr']);

    const List<String> speedKeys = <String>[
      'speed',
      'currentSpeed',
      'current_speed',
      'spd',
      'velocity',
      'gpsSpeed',
      'gps_speed',
      'lastSpeed',
      'last_speed',
      'speed_kph',
      'speedKph',
      'speed_kmh',
      'speedKmh',
      'spd_kph',
    ];

    const List<String> ignKeys = <String>[
      'ignition',
      'current_ignition',
      'ign',
      'acc',
      'ACC',
      'engineOn',
      'engine_on',
      'engine',
      'ignitionStatus',
      'ignition_status',
      'Ignition',
      'accStatus',
      'acc_status',
      'isIgnition',
      'is_ignition',
      'engineState',
      'engine_state',
    ];

    const List<String> motionKeys = <String>[
      'motion',
      'isMotion',
      'is_motion',
      'moving',
      'isMoving',
      'is_moving',
      'running',
      'isRunning',
      'is_running',
      'driving',
      'isDriving',
      'is_driving',
      'inTransit',
      'in_transit',
    ];

    const List<String> statusKeys = <String>[
      'status',
      'state',
      'vehicleStatus',
      'vehicle_status',
      'device_status',
      'deviceStatus',
      'currentStatus',
      'current_status',
      'activity',
      'motionStatus',
      'motion_status',
      'vehicle_state',
      'deviceState',
      'motion_state',
    ];

    final double parsedSpeed = asDoubleOrNull(src, speedKeys) ??
        asDoubleOrNull(json, speedKeys) ??
        asDoubleOrNull(srcAttrs, speedKeys) ??
        asDoubleOrNull(jsonAttrs, speedKeys) ??
        asDoubleOrNull(device, speedKeys) ??
        asDoubleOrNull(deviceAttrs, speedKeys) ??
        0.0;

    final bool isIgnition = asBool(src, ignKeys) ||
        asBool(json, ignKeys) ||
        asBool(srcAttrs, ignKeys) ||
        asBool(jsonAttrs, ignKeys) ||
        asBool(device, ignKeys) ||
        asBool(deviceAttrs, ignKeys) ||
        parsedSpeed > 2.0;

    final bool isMotion = asBool(src, motionKeys) ||
        asBool(json, motionKeys) ||
        asBool(srcAttrs, motionKeys) ||
        asBool(jsonAttrs, motionKeys) ||
        asBool(device, motionKeys) ||
        asBool(deviceAttrs, motionKeys);

    final bool isImmobilized = asBool(srcAttrs, <String>['blocked', 'out1', 'cut']) ||
        asBool(deviceAttrs, <String>['blocked', 'out1', 'cut']) ||
        asBool(json, <String>['blocked', 'out1', 'cut']);

    final bool isAcOff = asBool(srcAttrs, <String>['acOff', 'ac_off', 'cutAc', 'isAcCut', 'out2', 'relay2']) ||
        asBool(deviceAttrs, <String>['acOff', 'ac_off', 'cutAc', 'isAcCut', 'out2', 'relay2']) ||
        asBool(json, <String>['acOff', 'ac_off', 'cutAc', 'isAcCut', 'out2', 'relay2']);

    final String? parsedStatus = asStringOrNull(json, statusKeys) ??
        asStringOrNull(src, statusKeys) ??
        asStringOrNull(srcAttrs, statusKeys) ??
        asStringOrNull(jsonAttrs, statusKeys) ??
        asStringOrNull(device, statusKeys) ??
        asStringOrNull(deviceAttrs, statusKeys);

    return Vehicle(
      id: asString(json, <String>['_id', 'id', 'vehicleId', 'uuid']),
      name: asString(json, <String>['name', 'vehicleName', 'title', 'label']),
      registrationNumber: asString(json, <String>[
        'registrationNumber',
        'regNo',
        'registration',
        'plateNumber',
        'vehicleNumber',
        'number',
        'licensePlate',
      ]),
      imei: asString(json, <String>['imei', 'IMEI', 'deviceImei']).isNotEmpty
          ? asString(json, <String>['imei', 'IMEI', 'deviceImei'])
          : asString(device, <String>['imei', 'IMEI']),
      deviceId: asString(json, <String>['deviceId', 'device_id']).isNotEmpty
          ? asString(json, <String>['deviceId', 'device_id'])
          : asString(device, <String>['_id', 'id']),
      orgId: asString(json, <String>[
        'orgId',
        'organizationId',
        'organisationId',
        'org',
        'tenantId',
      ]),
      orgName: asString(json, <String>[
        'org_name',
        'orgName',
        'organizationName',
        'organization',
        'org',
      ]),
      type: _extractVehicleType(json, jsonAttrs, device),
      driverName: asStringOrNull(json, <String>[
        'driverName',
        'driver',
        'assignedDriver',
        'driverFullName',
      ]),
      driverPhone: asStringOrNull(json, <String>[
        'driverPhone',
        'driverMobile',
        'driverContact',
      ]),
      latitude: lat,
      longitude: lng,
      speed: parsedSpeed,
      heading: asDouble(
          src, <String>['heading', 'current_direction', 'course', 'bearing', 'direction', 'angle']),
      ignition: isIgnition,
      isMoving: isMotion,
      isImmobilized: isImmobilized,
      isAcOff: isAcOff,
      isOnline: asBool(json, <String>['is_online', 'isOnline', 'online'], fallback: true) &&
                asBool(src, <String>['is_online', 'isOnline', 'online'], fallback: true),
      odometer: () {
        double? val = asDoubleOrNull(
                src, <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']) ??
            asDoubleOrNull(srcAttrs,
                <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']) ??
            asDoubleOrNull(json,
                <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']) ??
            asDoubleOrNull(jsonAttrs,
                <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']) ??
            asDoubleOrNull(device,
                <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']) ??
            asDoubleOrNull(deviceAttrs,
                <String>['odometer', 'current_odometer', 'display_odometer', 'totalDistance', 'mileage', 'odo', 'total_distance', 'odokms', 'odometerReading', 'odometer_reading']);
        if (val != null && val > 500000) {
          val = val / 1000.0;
        }
        return val;
      }(),
      fuelLevel: () {
        const List<String> calibratedKeys = <String>[
          'calibrated_fuel',
          'calibratedFuel',
          'normalized_fuel',
          'normalizedFuel',
          'end_fuel',
          'endFuel',
          'current_fuel_level',
          'currentFuelLevel',
          'fuel_litres',
          'fuelLitres',
          'fuel_liters',
          'fuelLiters',
          'fuel_qty',
          'fuelQty',
          'litres',
          'liters',
        ];
        const List<String> fallbackKeys = <String>[
          'current_fuel',
          'currentFuel',
          'fuel',
          'fuelLevel',
          'fuel_level',
          'fuelPercent',
          'fuel_percent',
        ];
        double? val = asDoubleOrNull(src, calibratedKeys) ??
            asDoubleOrNull(srcAttrs, calibratedKeys) ??
            asDoubleOrNull(json, calibratedKeys) ??
            asDoubleOrNull(jsonAttrs, calibratedKeys) ??
            asDoubleOrNull(device, calibratedKeys) ??
            asDoubleOrNull(deviceAttrs, calibratedKeys);

        val ??= asDoubleOrNull(src, fallbackKeys) ??
            asDoubleOrNull(srcAttrs, fallbackKeys) ??
            asDoubleOrNull(json, fallbackKeys) ??
            asDoubleOrNull(jsonAttrs, fallbackKeys) ??
            asDoubleOrNull(device, fallbackKeys) ??
            asDoubleOrNull(deviceAttrs, fallbackKeys);

        // Reject raw ADC values (e.g. 2803, 4095). Calibrated fuel up to 1500L supported.
        if (val != null && val > 1500) {
          return null;
        }

        return val;
      }(),
      fuelUsed: () {
        const List<String> usedKeys = <String>[
          'fuel_used',
          'fuelUsed',
          'total_fuel_consumed',
          'totalFuelConsumed',
          'fuel_consumed',
          'fuelConsumed',
          'fuel_consumption',
          'fuelConsumption',
          'total_fuel_used',
          'totalFuelUsed',
          'today_fuel_used',
          'todayFuelUsed',
          'consumed_fuel',
          'consumedFuel',
          'fuel_loss',
          'fuelLoss',
        ];
        return asDoubleOrNull(src, usedKeys) ??
            asDoubleOrNull(srcAttrs, usedKeys) ??
            asDoubleOrNull(json, usedKeys) ??
            asDoubleOrNull(jsonAttrs, usedKeys) ??
            asDoubleOrNull(device, usedKeys) ??
            asDoubleOrNull(deviceAttrs, usedKeys);
      }(),
      batteryLevel:
          asDoubleOrNull(src, <String>['current_voltage', 'voltage', 'external_voltage']) ??
              asDoubleOrNull(
                  srcAttrs, <String>['current_voltage', 'voltage', 'external_voltage']) ??
              asDoubleOrNull(json, <String>['current_voltage', 'voltage', 'external_voltage']) ??
              asDoubleOrNull(jsonAttrs, <String>['current_voltage', 'voltage', 'external_voltage']),
      gsmSignal: asDoubleOrNull(src, <String>['gsm', 'gsmSignal', 'signal'])
              ?.round() ??
          asDoubleOrNull(srcAttrs, <String>['gsm', 'gsmSignal', 'signal'])
              ?.round(),
      satellites: () {
        const List<String> satKeys = <String>[
          'satellites',
          'sats',
          'gpsSatellites',
          'sat',
          'sat_count',
          'satcount',
          'satellite',
          'satelliteCount',
          'satellite_count',
          'satsCount',
          'gps_satellites',
        ];
        return asDoubleOrNull(src, satKeys)?.round() ??
            asDoubleOrNull(srcAttrs, satKeys)?.round() ??
            asDoubleOrNull(json, satKeys)?.round() ??
            asDoubleOrNull(jsonAttrs, satKeys)?.round() ??
            asDoubleOrNull(device, satKeys)?.round() ??
            asDoubleOrNull(deviceAttrs, satKeys)?.round();
      }(),
      address: asStringOrNull(src, <String>['address', 'location', 'place']) ??
          asStringOrNull(json, <String>['address', 'lastAddress']),
      lastPacketAt: asDate(src, <String>[
            'last_seen',
            'lastSeen',
            'lastPacketAt',
            'device_time',
            'deviceTime',
            'server_time',
            'serverTime',
            'timestamp',
            'lastUpdate',
            'time',
            'gpsTime',
            'fixTime',
            'updatedAt',
            'locTime',
            'loc_time',
            'commTime',
            'comm_time',
            'Loc Time',
            'Comm Time',
            'date',
            'device_date',
            'server_date'
          ]) ??
          asDate(srcAttrs, <String>[
            'last_seen',
            'lastSeen',
            'timestamp',
            'time',
            'gpsTime',
            'fixTime'
          ]) ??
          asDate(json, <String>[
            'lastPacketAt',
            'lastUpdate',
            'lastSeen',
            'last_seen',
            'updatedAt',
            'timestamp',
            'locTime',
            'loc_time',
            'commTime',
            'comm_time',
            'Loc Time',
            'Comm Time',
            'date'
          ]),
      statusChangedAt: asDate(src, <String>[
            'statusChangedAt',
            'status_changed_at',
            'stateChangedAt',
            'state_changed_at',
            'statusTime',
            'status_time',
            'stateTime',
            'state_time',
            'motionTime',
            'motion_time',
            'movingSince',
            'moving_since',
            'statusSince',
            'status_since',
            'startTime',
            'start_time',
          ]) ??
          asDate(json, <String>[
            'statusChangedAt',
            'status_changed_at',
            'stateChangedAt',
            'state_changed_at',
            'statusTime',
            'status_time',
            'stateTime',
            'state_time',
            'motionTime',
            'motion_time',
            'movingSince',
            'moving_since',
            'statusSince',
            'status_since',
            'startTime',
            'start_time',
          ]),
      expiryDate: () {
        const List<String> expKeys = <String>[
          'expiryDate',
          'expiry_date',
          'expirationTime',
          'expiration_time',
          'expiration',
          'expiresAt',
          'expires_at',
          'expireDate',
          'expire_date',
          'expireTime',
          'expire_time',
          'expiry',
          'expires',
          'validTill',
          'valid_till',
          'validUntil',
          'valid_until',
          'validTo',
          'valid_to',
          'validity',
          'validityDate',
          'validity_date',
          'subscriptionExpiry',
          'subscription_expiry',
          'subscriptionEndDate',
          'subscription_end_date',
          'subscriptionEnd',
          'subscription_end',
          'renewalDate',
          'renewal_date',
          'renewal',
          'licenseExpiry',
          'license_expiry',
          'contractExpiry',
          'contract_expiry',
          'contractEndDate',
          'contract_end_date',
          'dueDate',
          'due_date',
          'endDate',
          'end_date',
          'simExpiry',
          'sim_expiry',
          'deviceExpiry',
          'device_expiry',
          'deviceExpiration',
          'device_expiration',
          'rechargeExpiry',
          'recharge_expiry',
          'rechargeDate',
          'recharge_date',
        ];
        final Map<String, dynamic> sub =
            asMap(json, <String>['subscription', 'sub', 'contract', 'renewal', 'plan']);
        return asDate(json, expKeys) ??
            asDate(jsonAttrs, expKeys) ??
            asDate(sub, expKeys) ??
            asDate(device, expKeys) ??
            asDate(deviceAttrs, expKeys) ??
            asDate(src, expKeys) ??
            asDate(srcAttrs, expKeys);
      }(),
      speedLimit: asDoubleOrNull(jsonAttrs, <String>[
        'speedLimit',
        'maxSpeed',
        'overspeedLimit',
        'overSpeedLimit',
        'speedThreshold',
      ]) ?? asDoubleOrNull(json, <String>[
        'speedLimit',
        'maxSpeed',
        'overspeedLimit',
        'overSpeedLimit',
        'speedThreshold',
      ]),
      overspeedDurationAlert: asDoubleOrNull(jsonAttrs, <String>[
        'overspeedDurationAlert',
      ]) ?? asDoubleOrNull(json, <String>[
        'overspeedDurationAlert',
      ]),
      idleDurationAlert: asDoubleOrNull(jsonAttrs, <String>[
        'idleDurationAlert',
      ]) ?? asDoubleOrNull(json, <String>[
        'idleDurationAlert',
      ]),
      todayDistanceKm: () {
        const List<String> keys = <String>['todayDistance', 'distanceToday', 'dayDistance', 'today_distance', 'today_km', 'distance_today'];
        double? val = asDoubleOrNull(src, keys) ??
            asDoubleOrNull(srcAttrs, keys) ??
            asDoubleOrNull(json, keys) ??
            asDoubleOrNull(jsonAttrs, keys) ??
            asDoubleOrNull(device, keys) ??
            asDoubleOrNull(deviceAttrs, keys);
        // Traccar often reports distances in meters. If today's distance is e.g. 5000 (which is 5km),
        // we might want to convert. But if it's huge, definitely divide.
        // Usually, if it's > 500, it's likely meters. 500km in a day is rare but possible, 500m is common.
        if (val != null && val > 10000) {
          val = val / 1000.0;
        }
        return val;
      }(),
      estimatedMileage: () {
        const List<String> mileageKeys = <String>[
          'expectedMileage',
          'expected_mileage',
          'estimatedMileage',
          'estimated_mileage',
          'targetMileage',
          'target_mileage',
          'standardMileage',
          'standard_mileage',
          'avgMileage',
          'avg_mileage',
          'fuelEconomy',
          'fuel_economy',
          'kmpl',
          'mileageKmpl',
        ];
        return asDoubleOrNull(src, mileageKeys) ??
            asDoubleOrNull(srcAttrs, mileageKeys) ??
            asDoubleOrNull(json, mileageKeys) ??
            asDoubleOrNull(jsonAttrs, mileageKeys) ??
            asDoubleOrNull(device, mileageKeys) ??
            asDoubleOrNull(deviceAttrs, mileageKeys);
      }(),
      isActive: asBool(json, <String>['isActive', 'active', 'enabled'],
          fallback: true),
      rawStatus: parsedStatus,
      raw: json,
    );
  }

  /// Merges a partial `fleet:update` frame onto the existing vehicle.
  /// Socket frames often carry only lat/lng/speed — everything else is kept.
  Vehicle mergeLive(Map<String, dynamic> frame) {
    final Vehicle incoming = Vehicle.fromJson(<String, dynamic>{
      '_id': id,
      'name': name,
      ...frame,
    });

    final bool hasExplicitType = _hasExplicitVehicleType(frame);

    final bool hasExplicitSpeed = frame.containsKey('speed') ||
        frame.containsKey('currentSpeed') ||
        frame.containsKey('spd') ||
        (frame['attributes'] is Map &&
            ((frame['attributes'] as Map).containsKey('speed') ||
                (frame['attributes'] as Map).containsKey('spd')));

    final bool hasExplicitIgnition = frame.containsKey('ignition') ||
        frame.containsKey('ign') ||
        frame.containsKey('acc') ||
        frame.containsKey('engineOn') ||
        (frame['attributes'] is Map &&
            ((frame['attributes'] as Map).containsKey('ignition') ||
                (frame['attributes'] as Map).containsKey('acc') ||
                (frame['attributes'] as Map).containsKey('ign')));

    final bool hasExplicitMotion = frame.containsKey('motion') ||
        frame.containsKey('isMoving') ||
        frame.containsKey('moving') ||
        frame.containsKey('running') ||
        frame.containsKey('isRunning') ||
        (frame['attributes'] is Map &&
            ((frame['attributes'] as Map).containsKey('motion') ||
                (frame['attributes'] as Map).containsKey('moving')));

    bool acceptLocation = true;

    if (frame['attributes'] is Map) {
      final Map<String, dynamic> attrs = Map<String, dynamic>.from(frame['attributes'] as Map);
      if (attrs['valid'] == false || attrs['outdated'] == true) {
        acceptLocation = false;
      }
      
      final num? accuracy = asDoubleOrNull(attrs, <String>['accuracy', 'hdop']);
      if (accuracy != null && accuracy > 100) {
        acceptLocation = false;
      }
    }

    if (incoming.satellites != null && incoming.satellites! < 3 && incoming.satellites! > 0) {
      acceptLocation = false;
    }

    // Guard against coordinates outside India bounding box (6-38°N, 65-100°E) or 0,0
    if (incoming.latitude != null && incoming.longitude != null) {
      final double inLat = incoming.latitude!;
      final double inLng = incoming.longitude!;
      if (inLat == 0 && inLng == 0) {
        acceptLocation = false;
      } else if (inLat < 6.0 || inLat > 38.0 || inLng < 65.0 || inLng > 100.0) {
        acceptLocation = false;
      }
    }

    double? nextOdometer = incoming.odometer;
    double? nextTodayDistanceKm = incoming.todayDistanceKm;

    if (lastPacketAt != null && incoming.lastPacketAt != null) {
      final double packetDiffSecs =
          incoming.lastPacketAt!.difference(lastPacketAt!).inMilliseconds /
              1000.0;
      if (packetDiffSecs < -2.0) {
        return this;
      }
    }

    if (acceptLocation && latitude != null && longitude != null && incoming.latitude != null && incoming.longitude != null && lastPacketAt != null) {
      final double lat1 = latitude! * math.pi / 180;
      final double lon1 = longitude! * math.pi / 180;
      final double lat2 = incoming.latitude! * math.pi / 180;
      final double lon2 = incoming.longitude! * math.pi / 180;

      final double dLat = lat2 - lat1;
      final double dLon = lon2 - lon1;

      final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
          math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
      final double c = 2 * math.asin(math.sqrt(a));
      final double distanceMeters = 6371000 * c;

      final DateTime newPacketTime = incoming.lastPacketAt ?? DateTime.now();
      final double timeDiffSecs = newPacketTime.difference(lastPacketAt!).inMilliseconds.toDouble() / 1000.0;

      // ── MONOTONIC TIMESTAMP GUARD ─────────────────────────────────
      // If the incoming packet's deviceTime is OLDER than our current lastPacketAt
      // (by more than a 2-second clock jitter tolerance), reject the location.
      // This prevents out-of-order / buffered GPS packets from moving the marker
      // BACKWARD along the road, which is the root cause of the trail dragging line.
      // Without this, a delayed packet from 30s ago at 200m behind passes the
      // 220 km/h teleport guard (200m/30s = 24 km/h) and moves the pin backward.
      if (timeDiffSecs < -2.0) {
        acceptLocation = false;
      }

      // ── GPS DRIFT FILTER ──
      // If vehicle is stationary (speed <= 2 and not moving and ignition off),
      // ignore jitter movements < 12 meters so the parked pin stays locked in place!
      final bool isMovingPacket = (hasExplicitSpeed ? incoming.speed > 3 : (incoming.speed != 0 ? incoming.speed > 3 : speed > 3)) ||
          (hasExplicitMotion && incoming.isMoving) ||
          (hasExplicitIgnition && incoming.ignition);

      if (!isMovingPacket && distanceMeters < 12.0) {
        // Stationary jitter — keep locked to previous coordinates to prevent visual drift
        acceptLocation = false;
      } else if (acceptLocation && timeDiffSecs.abs() > 1.0) {
        // Teleport jump filter: commercial vehicles cannot exceed 220 km/h over > 150m
        final double speedKmph = (distanceMeters / timeDiffSecs.abs()) * 3.6;
        if (speedKmph > 220 && distanceMeters > 150) {
          acceptLocation = false;
        }
      } else if (distanceMeters > 500) {
        // Sub-second jump > 500m is an impossible teleport
        acceptLocation = false;
      }

      if (acceptLocation && distanceMeters > 0 && incoming.odometer == null) {
        final double currentSpeed = hasExplicitSpeed ? incoming.speed : (incoming.speed != 0 ? incoming.speed : speed);
        if (currentSpeed > 2.0) {
          final double distKm = distanceMeters / 1000.0;
          if (odometer != null) {
            nextOdometer = odometer! + distKm;
          }
          if (todayDistanceKm != null && incoming.todayDistanceKm == null) {
            nextTodayDistanceKm = todayDistanceKm! + distKm;
          }
        }
      }
    }

    final bool hasExplicitOnline = frame.containsKey('is_online') ||
        frame.containsKey('isOnline') ||
        frame.containsKey('online');

    final bool nextIsOnline = hasExplicitOnline
        ? incoming.isOnline
        : isOnline;

    final double effectiveSpeed = hasExplicitSpeed ? incoming.speed : (incoming.speed != 0 ? incoming.speed : speed);

    final Vehicle mergedDraft = copyWith(
      type: hasExplicitType ? incoming.type : type,
      latitude: acceptLocation ? (incoming.latitude ?? latitude) : latitude,
      longitude: acceptLocation ? (incoming.longitude ?? longitude) : longitude,
      speed: effectiveSpeed,
      heading: incoming.heading != 0 ? incoming.heading : heading,
      ignition: hasExplicitIgnition
          ? incoming.ignition
          : (effectiveSpeed > 10.0 ? true : ignition),
      isMoving: hasExplicitMotion ? incoming.isMoving : isMoving,
      isOnline: nextIsOnline,
      odometer: nextOdometer ?? odometer,
      fuelLevel: (incoming.fuelLevel != null &&
              incoming.fuelLevel! >= 0 &&
              incoming.fuelLevel! <= 1500)
          ? incoming.fuelLevel
          : fuelLevel,
      fuelUsed: incoming.fuelUsed ?? fuelUsed,
      estimatedMileage: incoming.estimatedMileage ?? estimatedMileage,
      batteryLevel: incoming.batteryLevel ?? batteryLevel,
      gsmSignal: incoming.gsmSignal ?? gsmSignal,
      satellites: incoming.satellites ?? satellites,
      address: incoming.address ?? address,
      lastPacketAt: incoming.lastPacketAt ?? lastPacketAt,
      todayDistanceKm: nextTodayDistanceKm ?? todayDistanceKm,
      expiryDate: incoming.expiryDate ?? expiryDate,
      rawStatus: incoming.rawStatus,
      clearRawStatus: incoming.rawStatus == null &&
          (hasExplicitIgnition || hasExplicitSpeed || hasExplicitMotion),
      raw: <String, dynamic>{...raw, ...frame},
    );

    final VehicleStatus oldStatus = status;
    final VehicleStatus newStatus = mergedDraft.status;

    // ── STATUS-CHANGE GUARD ───────────────────────────────────────────────
    // If the server sent an authoritative statusSince timestamp (via the
    // backend fix), prefer it unconditionally. This is always accurate.
    //
    // If no server timestamp is available, we compute the transition locally.
    // IMPORTANT: Speed often oscillates around the 2 km/h threshold (e.g.
    // a vehicle does 1.8 → 2.1 → 1.9 → 2.3 km/h in a 30-second window).
    // Without a guard, every oscillation would reset statusChangedAt to now(),
    // showing "Moving Since (0s)" on every packet.
    //
    // Hysteresis dead-band:
    //   - Already MOVING → only stop being moving below 1.0 km/h  (not at 2.0)
    //   - Already STOPPED/IDLE → only start moving above 3.0 km/h (not at 2.0)
    // This prevents micro-transitions while preserving correct macroscopic state.
    DateTime? finalStatusChangedAt;
    if (incoming.statusChangedAt != null) {
      // Server supplied an authoritative timestamp — use it when status matches
      if (oldStatus != newStatus) {
        // Genuine transition: use the server's since-timestamp
        finalStatusChangedAt = incoming.statusChangedAt;
      } else {
        // Same status: preserve the earlier timestamp (don't move it forward)
        final DateTime? serverTs = incoming.statusChangedAt;
        if (statusChangedAt == null) {
          finalStatusChangedAt = serverTs;
        } else if (serverTs != null && serverTs.isBefore(statusChangedAt!)) {
          // Prefer the earlier (older) timestamp — it's the real start of the state
          finalStatusChangedAt = serverTs;
        } else {
          finalStatusChangedAt = statusChangedAt;
        }
      }
    } else if (oldStatus != newStatus) {
      // No server timestamp — genuine transition detected locally.
      // Apply hysteresis: only commit the transition when speed has crossed
      // clearly past the boundary, not just oscillating around it.
      final double currentSpd = mergedDraft.speed;
      bool committedTransition = true;

      if (oldStatus == VehicleStatus.moving && newStatus != VehicleStatus.moving) {
        // Was moving → now not moving: only commit if speed < 1.0 km/h
        if (currentSpd >= 1.0) committedTransition = false;
      } else if (oldStatus != VehicleStatus.moving && newStatus == VehicleStatus.moving) {
        // Was stopped/idle → now moving: only commit if speed > 3.0 km/h
        if (currentSpd <= 3.0) committedTransition = false;
      }

      if (committedTransition) {
        finalStatusChangedAt = DateTime.now();
      } else {
        // Oscillation — treat as same status, preserve existing timestamp
        finalStatusChangedAt = statusChangedAt;
      }
    } else {
      // Same status: preserve the existing timestamp always
      finalStatusChangedAt = statusChangedAt;
    }

    return mergedDraft.copyWith(statusChangedAt: finalStatusChangedAt);
  }

  /// Returns `this` (an authoritative REST snapshot from `/vehicles`)
  /// overlaid with fresher live telemetry from [telemetry] so admin edits such
  /// as `type`, `name`, `metadata`, or thresholds are never discarded when the
  /// cached or socket frame has an equal or newer GPS packet timestamp.
  Vehicle mergeNewerTelemetry(Vehicle telemetry) {
    final Map<String, dynamic> mergedRaw = <String, dynamic>{
      ...telemetry.raw,
      ...raw,
    };
    return copyWith(
      latitude: telemetry.latitude ?? latitude,
      longitude: telemetry.longitude ?? longitude,
      speed: telemetry.speed,
      heading: telemetry.heading != 0 ? telemetry.heading : heading,
      ignition: telemetry.ignition,
      isMoving: telemetry.isMoving,
      isImmobilized: telemetry.isImmobilized,
      isAcOff: telemetry.isAcOff,
      isOnline: telemetry.isOnline,
      odometer: telemetry.odometer ?? odometer,
      fuelLevel: telemetry.fuelLevel ?? fuelLevel,
      fuelUsed: telemetry.fuelUsed ?? fuelUsed,
      estimatedMileage: estimatedMileage ?? telemetry.estimatedMileage,
      batteryLevel: telemetry.batteryLevel ?? batteryLevel,
      gsmSignal: telemetry.gsmSignal ?? gsmSignal,
      satellites: telemetry.satellites ?? satellites,
      address: telemetry.address ?? address,
      lastPacketAt: telemetry.lastPacketAt ?? lastPacketAt,
      statusChangedAt: telemetry.statusChangedAt ?? statusChangedAt,
      todayDistanceKm: telemetry.todayDistanceKm ?? todayDistanceKm,
      rawStatus: telemetry.rawStatus,
      clearRawStatus: telemetry.rawStatus == null,
      raw: mergedRaw,
    );
  }

  Vehicle copyWith({
    String? name,
    String? registrationNumber,
    String? type,
    String? driverName,
    String? driverPhone,
    double? latitude,
    double? longitude,
    double? speed,
    double? heading,
    bool? ignition,
    bool? isMoving,
    double? odometer,
    double? fuelLevel,
    double? fuelUsed,
    double? estimatedMileage,
    double? batteryLevel,
    int? gsmSignal,
    int? satellites,
    String? address,
    DateTime? lastPacketAt,
    DateTime? statusChangedAt,
    DateTime? expiryDate,
    double? speedLimit,
    double? overspeedDurationAlert,
    double? idleDurationAlert,
    double? todayDistanceKm,
    bool? isActive,
    String? rawStatus,
    bool clearRawStatus = false,
    Map<String, dynamic>? raw,
    bool? isImmobilized,
    bool? isAcOff,
    bool? isOnline,
    String? orgName,
  }) =>
      Vehicle(
        id: id,
        name: name ?? this.name,
        registrationNumber: registrationNumber ?? this.registrationNumber,
        imei: imei,
        deviceId: deviceId,
        orgId: orgId,
        orgName: orgName ?? this.orgName,
        type: type ?? this.type,
        driverName: driverName ?? this.driverName,
        driverPhone: driverPhone ?? this.driverPhone,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        speed: speed ?? this.speed,
        heading: heading ?? this.heading,
        ignition: ignition ?? this.ignition,
        isMoving: isMoving ?? this.isMoving,
        odometer: odometer ?? this.odometer,
        fuelLevel: fuelLevel ?? this.fuelLevel,
        fuelUsed: fuelUsed ?? this.fuelUsed,
        estimatedMileage: estimatedMileage ?? this.estimatedMileage,
        batteryLevel: batteryLevel ?? this.batteryLevel,
        gsmSignal: gsmSignal ?? this.gsmSignal,
        satellites: satellites ?? this.satellites,
        address: address ?? this.address,
        lastPacketAt: lastPacketAt ?? this.lastPacketAt,
        statusChangedAt: statusChangedAt ?? this.statusChangedAt,
        expiryDate: expiryDate ?? this.expiryDate,
        speedLimit: speedLimit ?? this.speedLimit,
        overspeedDurationAlert: overspeedDurationAlert ?? this.overspeedDurationAlert,
        idleDurationAlert: idleDurationAlert ?? this.idleDurationAlert,
        todayDistanceKm: todayDistanceKm ?? this.todayDistanceKm,
        isActive: isActive ?? this.isActive,
        rawStatus: clearRawStatus ? null : (rawStatus ?? this.rawStatus),
        raw: raw ?? this.raw,
        isImmobilized: isImmobilized ?? this.isImmobilized,
        isAcOff: isAcOff ?? this.isAcOff,
        isOnline: isOnline ?? this.isOnline,
      );

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        registrationNumber,
        latitude,
        longitude,
        speed,
        heading,
        ignition,
        isMoving,
        isOnline,
        lastPacketAt,
        fuelLevel,
        fuelUsed,
        estimatedMileage,
        batteryLevel,
        address,
        expiryDate,
        rawStatus,
        isImmobilized,
        isAcOff,
        todayDistanceKm,
        odometer,
        satellites,
        gsmSignal,
        speedLimit,
        isActive,
        type,
        driverName,
      ];

  /// Effective mileage (km/L) for range estimation.
  double? get effectiveMileage {
    if (estimatedMileage != null && estimatedMileage! > 0) return estimatedMileage;
    final dynamic meta = raw['metadata'];
    final dynamic m = raw['manual_mileage'] ??
        raw['expected_mileage'] ??
        (meta is Map ? (meta['expectedMileage'] ?? meta['mileage']) : null);
    if (m != null) {
      final double? parsed = double.tryParse(m.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  /// Resolves per-tank fuel readings from `raw['tanks']` / `raw['tanksTelemetry']`
  /// and `metadata.fuelCalibration.tanks`, falling back to single-tank `fuelLevel`.
  List<TankReading> get tankReadings {
    final dynamic meta = raw['metadata'];
    final Map<dynamic, dynamic> metaMap = meta is Map ? meta : const <dynamic, dynamic>{};
    final dynamic fuelCal = metaMap['fuelCalibration'];
    final Map<dynamic, dynamic> fuelCalMap = fuelCal is Map ? fuelCal : const <dynamic, dynamic>{};
    final dynamic fuelConfig = metaMap['fuelConfig'];
    final Map<dynamic, dynamic> fuelConfigMap = fuelConfig is Map ? fuelConfig : const <dynamic, dynamic>{};

    final dynamic tanksCfgRaw = fuelCalMap['tanks'];
    final Map<dynamic, dynamic> tanksCfg = tanksCfgRaw is Map ? tanksCfgRaw : const <dynamic, dynamic>{};

    final dynamic tanksTelemRaw = raw['tanks'] ?? raw['tanksTelemetry'];
    final Map<dynamic, dynamic> tanksTelem = tanksTelemRaw is Map ? tanksTelemRaw : const <dynamic, dynamic>{};

    final int configuredNoOfTanks = int.tryParse(
          (fuelConfigMap['noOfTank'] ??
                  fuelCalMap['noOfTank'] ??
                  metaMap['numberOfTanks'] ??
                  metaMap['numTank'] ??
                  metaMap['noOfTank'] ??
                  1)
              .toString(),
        ) ??
        1;

    final bool isMulti = configuredNoOfTanks >= 2 || tanksCfg.length >= 2 || tanksTelem.length >= 2;
    final double totalFuel = fuelLevel ?? 0.0;

    if (!isMulti) {
      final double cap = double.tryParse(
            (raw['tank_capacity'] ??
                    raw['tankCapacity'] ??
                    metaMap['tankSize'] ??
                    fuelCalMap['tankSize'] ??
                    fuelConfigMap['tankSize'] ??
                    0)
                .toString(),
          ) ??
          0.0;
      final int pct = cap > 0 ? ((totalFuel / cap) * 100).round().clamp(0, 100) : 0;
      return <TankReading>[
        TankReading(
          tankIndex: 1,
          name: 'Tank 1',
          litres: totalFuel,
          capacity: cap,
          percentage: pct,
        ),
      ];
    }

    Map<dynamic, dynamic> pick(Map<dynamic, dynamic> map, int idx) {
      final dynamic v = map['$idx'] ?? map[idx];
      return v is Map ? v : const <dynamic, dynamic>{};
    }

    final int count = [configuredNoOfTanks, tanksCfg.length, tanksTelem.length, 2].reduce((a, b) => a > b ? a : b);
    final List<TankReading> list = <TankReading>[];
    bool anyMissing = false;

    for (int i = 1; i <= count; i++) {
      final Map<dynamic, dynamic> cfg = pick(tanksCfg, i);
      final Map<dynamic, dynamic> telem = pick(tanksTelem, i);
      final double cap = double.tryParse(
            (telem['capacity'] ?? cfg['tankSize'] ?? cfg['capacity'] ?? (i == 1 ? metaMap['tankSize'] : 0) ?? 0)
                .toString(),
          ) ??
          0.0;
      final double? litres = telem['litres'] != null ? double.tryParse(telem['litres'].toString()) : null;
      if (litres == null) anyMissing = true;
      final double resolvedLitres = litres ?? 0.0;
      final int pct = telem['fillPercentage'] != null
          ? (int.tryParse(telem['fillPercentage'].toString()) ?? 0).clamp(0, 100)
          : (cap > 0 ? ((resolvedLitres / cap) * 100).round().clamp(0, 100) : 0);

      list.add(
        TankReading(
          tankIndex: i,
          name: 'Tank $i',
          litres: resolvedLitres,
          capacity: cap,
          percentage: pct,
        ),
      );
    }

    // Only distribute proportionally if NO individual tank readings exist
    if (anyMissing && list.every((t) => t.litres == 0.0) && totalFuel > 0) {
      final double sumCap = list.fold<double>(0.0, (s, t) => s + t.capacity);
      if (sumCap > 0) {
        return list.map((t) {
          final double l = totalFuel * (t.capacity / sumCap);
          final int pct = t.capacity > 0 ? ((l / t.capacity) * 100).round().clamp(0, 100) : 0;
          return TankReading(
            tankIndex: t.tankIndex,
            name: t.name,
            litres: l,
            capacity: t.capacity,
            percentage: pct,
          );
        }).toList();
      }
    }

    return list;
  }

  bool get hasTwoTanks => tankReadings.length >= 2;
}

class TankReading {
  const TankReading({
    required this.tankIndex,
    required this.name,
    required this.litres,
    required this.capacity,
    required this.percentage,
  });

  final int tankIndex;
  final String name;
  final double litres;
  final double capacity;
  final int percentage;
}
