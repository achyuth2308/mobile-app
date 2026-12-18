import '../../data/models/report_models.dart';
import '../../data/models/vehicle.dart';

enum LicenseTier {
  standard(1),
  standardPro(2),
  advanced(3),
  premium(4);

  const LicenseTier(this.rank);
  final int rank;
}

LicenseTier getVehicleLicenseTier(Vehicle v) {
  final meta = v.metadata ?? const <String, dynamic>{};
  final explicitType = (meta['licenceType'] ?? meta['licence_type'] ?? '')
      .toString()
      .trim()
      .toLowerCase();

  if (explicitType.contains('standard pro') || explicitType.contains('starter')) {
    return LicenseTier.standardPro;
  }
  if (explicitType == 'standard' ||
      explicitType == 'basic' ||
      explicitType.contains('basic') ||
      explicitType.contains('standard')) {
    return LicenseTier.standard;
  }
  if (explicitType.contains('advanced')) {
    return LicenseTier.advanced;
  }
  if (explicitType.contains('premium') || explicitType.contains('enterprise')) {
    return LicenseTier.premium;
  }

  final licId = (meta['licenceId'] ?? meta['licenceNo'] ?? '')
      .toString()
      .trim()
      .toUpperCase();
  if (licId.startsWith('ST')) return LicenseTier.standardPro;
  if (licId.startsWith('BC')) return LicenseTier.standard;
  if (licId.startsWith('AD')) return LicenseTier.advanced;
  if (licId.startsWith('EN') || licId.startsWith('PR')) {
    return LicenseTier.premium;
  }

  return LicenseTier.standard;
}

LicenseTier getFleetMaxLicenseTier(List<Vehicle> vehicles) {
  if (vehicles.isEmpty) return LicenseTier.standard;
  var maxTier = LicenseTier.standard;
  for (final v in vehicles) {
    final tier = getVehicleLicenseTier(v);
    if (tier.rank > maxTier.rank) {
      maxTier = tier;
    }
  }
  return maxTier;
}

LicenseTier minTierForReport(ReportType type) => switch (type) {
      // Standard
      ReportType.trip ||
      ReportType.distance ||
      ReportType.routeHistory ||
      ReportType.ignition ||
      ReportType.overspeeding ||
      ReportType.stoppages ||
      ReportType.idle ||
      ReportType.dailyTrip =>
        LicenseTier.standard,
      // Standard Pro (Standard Plus)
      ReportType.activity ||
      ReportType.manualTrip ||
      ReportType.geofenceTransit ||
      ReportType.geofenceSinglePlace ||
      ReportType.nonSensorFuel =>
        LicenseTier.standardPro,
      // Advanced
      ReportType.fuelConsolidated ||
      ReportType.fuelRefill ||
      ReportType.fuelTheft ||
      ReportType.fuelConsumption ||
      ReportType.fuelKmpl ||
      ReportType.fuelLph =>
        LicenseTier.advanced,
      // Premium
      ReportType.consolidated || ReportType.individual => LicenseTier.premium,
    };

bool canAccessReport(ReportType type, List<Vehicle> vehicles) {
  final fleetTier = getFleetMaxLicenseTier(vehicles);
  return fleetTier.rank >= minTierForReport(type).rank;
}
