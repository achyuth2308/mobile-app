import '../../data/models/vehicle.dart';

/// Utilities for resolving subscription license tiers from vehicle metadata.
/// Strictly follows production rules from `fueltracks1/frontend/src/utils/licenseUtils.js`.
class LicenseTierUtils {
  LicenseTierUtils._();

  /// Returns the license tier ('Standard' | 'Standard Pro' | 'Advanced' | 'Premium') for a vehicle.
  static String getVehicleLicenseTier(Vehicle v) {
    final Map<String, dynamic> raw = v.raw;
    final dynamic metaRaw = raw['metadata'];
    final Map<String, dynamic> meta = (metaRaw is Map<String, dynamic>)
        ? metaRaw
        : (metaRaw is Map ? Map<String, dynamic>.from(metaRaw) : <String, dynamic>{});

    // 1. Explicit licenceType check (case-insensitive)
    final String explicitType = (meta['licenceType'] ??
            meta['licence_type'] ??
            raw['licenceType'] ??
            raw['licence_type'] ??
            '')
        .toString()
        .trim()
        .toLowerCase();

    if (explicitType == 'standard pro' ||
        explicitType == 'starter' ||
        explicitType.contains('standard pro') ||
        explicitType.contains('starter')) {
      return 'Standard Pro';
    }
    if (explicitType == 'standard' ||
        explicitType == 'basic' ||
        explicitType.contains('standard') ||
        explicitType.contains('basic')) {
      return 'Standard';
    }
    if (explicitType == 'advanced' || explicitType.contains('advanced')) {
      return 'Advanced';
    }
    if (explicitType == 'premium' ||
        explicitType == 'enterprise' ||
        explicitType.contains('premium') ||
        explicitType.contains('enterprise')) {
      return 'Premium';
    }

    // 2. Licence ID prefix check:
    // BC = Standard (formerly Basic)
    // ST = Standard Pro (formerly Starter)
    // AD = Advanced
    // EN / PR = Premium
    final String licId = (meta['licenceId'] ??
            meta['licence_id'] ??
            meta['licenceNo'] ??
            meta['licence_no'] ??
            raw['licenceId'] ??
            raw['licence_id'] ??
            raw['licenceNo'] ??
            raw['licence_no'] ??
            '')
        .toString()
        .trim()
        .toUpperCase();

    if (licId.startsWith('ST')) return 'Standard Pro';
    if (licId.startsWith('BC')) return 'Standard';
    if (licId.startsWith('AD')) return 'Advanced';
    if (licId.startsWith('EN') || licId.startsWith('PR')) return 'Premium';

    return 'Standard';
  }

  /// Resolves the overall fleet tier (highest tier in the fleet, matching web `getFleetMaxLicenseTier`).
  static String resolveLicenseTier(List<Vehicle> vehicles) {
    if (vehicles.isEmpty) return 'Standard';

    int maxRank = 0;
    String maxTier = 'Standard';

    for (final Vehicle v in vehicles) {
      final String t = getVehicleLicenseTier(v);
      final int rank = switch (t) {
        'Premium' => 4,
        'Advanced' => 3,
        'Standard Pro' => 2,
        _ => 1,
      };
      if (rank > maxRank) {
        maxRank = rank;
        maxTier = t;
      }
    }

    return maxTier;
  }

  /// Whether the resolved tier includes WhatsApp alerts for free.
  /// STRICT: Only Advanced and Premium include free WhatsApp alerts.
  /// Standard and Standard Pro are NEVER free; customer must purchase add-on.
  static bool isWhatsAppIncluded(String tier) {
    final String t = tier.trim().toLowerCase();
    if (t.contains('standard') ||
        t.contains('basic') ||
        t.contains('starter') ||
        t.contains('pro') ||
        t.contains('plus')) {
      return false;
    }
    return t.contains('advanced') ||
        t.contains('premium') ||
        t.contains('enterprise');
  }

  /// Compliance & Fleet P&L is available on Standard Pro (Standard Plus),
  /// Advanced, and Premium tiers (plus superadmin/dealer).
  static bool hasCompliancePnlAccess(
    List<Vehicle> vehicles, {
    String? userRole,
  }) {
    final String role = (userRole ?? '').trim().toLowerCase();
    if (role == 'superadmin' || role == 'dealer') return true;
    if (vehicles.isEmpty) return true;
    const Map<String, int> rank = <String, int>{
      'Standard': 1,
      'Standard Pro': 2,
      'Advanced': 3,
      'Premium': 4,
    };
    int maxRank = 1;
    for (final Vehicle v in vehicles) {
      final int r = rank[getVehicleLicenseTier(v)] ?? 1;
      if (r > maxRank) maxRank = r;
    }
    return maxRank >= 2;
  }
}
