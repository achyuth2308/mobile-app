import 'package:flutter/material.dart';

/// Maps a vehicle type string from the API to an icon.
class VehicleIcons {
  const VehicleIcons._();

  static IconData forType(String type) {
    final String normalized = type.toLowerCase().trim();
    switch (normalized) {
      case 'truck':
      case 'lorry':
      case 'tipper':
      case 'dumper':
      case 'hyva':
      case 'hgv':
      case 'lcv':
      case 'hcv':
      case 'trailer':
      case 'pickup':
      case 'cargo':
      case 'tempo':
        return Icons.local_shipping_rounded;
      case 'bus':
      case 'coach':
      case 'minibus':
      case 'mini_bus':
      case 'school_bus':
      case 'van':
      case 'minivan':
      case 'traveller':
        return Icons.directions_bus_rounded;
      case 'scooter':
      case 'scooty':
      case 'vespa':
      case 'activa':
      case 'moped':
        return Icons.moped_rounded;
      case 'bike':
      case 'motorcycle':
      case 'motorbike':
      case 'two-wheeler':
      case 'two_wheeler':
        return Icons.two_wheeler_rounded;
      case 'auto':
      case 'rickshaw':
      case 'autorickshaw':
      case 'tuk-tuk':
      case 'tuktuk':
      case 'three-wheeler':
      case '3-wheeler':
        return Icons.electric_rickshaw_rounded;
      case 'borewell':
      case 'drilling':
      case 'drilling_rig':
      case 'rig':
        return Icons.hardware_rounded;
      case 'crane':
      case 'crawler_crane':
      case 'mobile_crane':
        return Icons.precision_manufacturing_rounded;
      case 'jcb':
      case 'hitachi':
      case 'excavator':
      case 'poclain':
      case 'backhoe':
      case 'loader':
      case 'dozer':
      case 'earthmover':
      case 'grader':
      case 'roller':
        return Icons.construction_rounded;
      case 'tractor':
      case 'harvester':
        return Icons.agriculture_rounded;
      case 'generator':
      case 'genset':
      case 'dg_set':
      case 'dgset':
        return Icons.electrical_services_rounded;
      case 'ambulance':
        return Icons.emergency_rounded;
      case 'taxi':
      case 'cab':
        return Icons.local_taxi_rounded;
      case 'tanker':
        return Icons.propane_tank_rounded;
      case 'bull':
        return Icons.pets_rounded;
      case 'boat':
      case 'ship':
        return Icons.directions_boat_rounded;
      case 'container':
        return Icons.inventory_2_rounded;
      case 'car':
      case 'suv':
      case 'sedan':
      case 'hatchback':
      case 'jeep':
      case 'mpv':
        return Icons.directions_car_rounded;
    }

    if (normalized.contains('ambulance')) return Icons.emergency_rounded;
    if (normalized.contains('generator') ||
        normalized.contains('genset') ||
        normalized.contains('dg set') ||
        normalized.contains('dg_set')) {
      return Icons.electrical_services_rounded;
    }
    if (normalized.contains('borewell') ||
        normalized.contains('drilling') ||
        normalized.contains('rig')) {
      return Icons.hardware_rounded;
    }
    if (normalized.contains('crane')) return Icons.precision_manufacturing_rounded;
    if (normalized.contains('jcb') ||
        normalized.contains('hitachi') ||
        normalized.contains('excavator') ||
        normalized.contains('poclain') ||
        normalized.contains('backhoe') ||
        normalized.contains('loader') ||
        normalized.contains('dozer') ||
        normalized.contains('earthmover')) {
      return Icons.construction_rounded;
    }
    if (normalized.contains('tractor') || normalized.contains('harvester')) {
      return Icons.agriculture_rounded;
    }
    if (normalized.contains('rickshaw') ||
        normalized.contains('tuktuk') ||
        normalized.contains('tuk-tuk') ||
        normalized.contains('3-wheeler') ||
        normalized.contains('three-wheeler')) {
      return Icons.electric_rickshaw_rounded;
    }
    if (normalized.contains('scooter') ||
        normalized.contains('scooty') ||
        normalized.contains('moped')) {
      return Icons.moped_rounded;
    }
    if (normalized.contains('bike') ||
        normalized.contains('motor') ||
        normalized.contains('two-wheeler') ||
        normalized.contains('two wheeler') ||
        normalized.contains('2-wheeler')) {
      return Icons.two_wheeler_rounded;
    }
    if (normalized.contains('bus') ||
        normalized.contains('coach') ||
        normalized.contains('traveller')) {
      return Icons.directions_bus_rounded;
    }
    if (normalized.contains('tanker')) return Icons.propane_tank_rounded;
    if (normalized.contains('truck') ||
        normalized.contains('lorry') ||
        normalized.contains('tipper') ||
        normalized.contains('dumper') ||
        normalized.contains('trailer') ||
        normalized.contains('wheeler')) {
      return Icons.local_shipping_rounded;
    }
    if (normalized.contains('taxi') || normalized.contains('cab')) {
      return Icons.local_taxi_rounded;
    }
    return Icons.directions_car_rounded;
  }

  static IconData forAlert(String type) => switch (type.toLowerCase().trim()) {
        'overspeed' || 'overspeeding' || 'continuous_overspeed' => Icons.speed_rounded,
        'geofence' || 'geofence_enter' || 'geofenceenter' => Icons.login_rounded,
        'geofence_exit' || 'geofenceexit' => Icons.logout_rounded,
        'ignition_on' => Icons.power_settings_new_rounded,
        'ignition_off' => Icons.power_off_rounded,
        'trip_started' || 'trip_start' || 'trip_begin' || 'start_trip' => Icons.navigation_rounded,
        'trip_ended' || 'trip_end' || 'trip_completed' => Icons.flag_rounded,
        'sos' || 'panic' => Icons.sos_rounded,
        'main_battery_disconnected' || 'power_cut' || 'power_disconnected' => Icons.power_off_rounded,
        'main_battery_connected' => Icons.battery_charging_full_rounded,
        'low_battery' => Icons.battery_alert_rounded,
        'harsh_braking' => Icons.warning_amber_rounded,
        'harsh_acceleration' => Icons.rocket_launch_rounded,
        'idle' || 'excessive_idle' || 'excessive_idling' => Icons.timer_rounded,
        'tow' => Icons.car_crash_rounded,
        'stoppage' => Icons.motion_photos_paused_rounded,
        'maintenance' => Icons.build_rounded,
        'moving' || 'start_moving' => Icons.moving_rounded,
        'stopped' => Icons.pause_circle_rounded,
        'parking' => Icons.local_parking_rounded,
        'theft' || 'theft_alarm' => Icons.alarm_rounded,
        _ => Icons.notifications_active_rounded,
      };
}
