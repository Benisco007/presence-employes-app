import 'dart:math';

/// Modèles du marquage de présence (Marie-Josée, issues #11 à #13).
/// Contrat : docs/api.md. Présence à l'arrivée uniquement.

enum AttendanceStatus {
  present('present', "À l'heure"),
  late('late', 'En retard'),
  absent('absent', 'Absent'),
  leave('leave', 'En congé'),
  toVerify('to_verify', 'À vérifier'),
  pending('pending', 'En attente de synchronisation');

  const AttendanceStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static AttendanceStatus fromApi(String? value) => values.firstWhere(
    (s) => s.apiValue == value,
    orElse: () => AttendanceStatus.toVerify,
  );
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.clientUuid,
    required this.capturedAt,
    required this.status,
    this.id,
    this.attendanceDate,
    this.receivedAt,
    this.latitude,
    this.longitude,
    this.gpsAccuracy,
    this.syncStatus = 'synced',
  });

  final int? id;
  final String clientUuid;
  final String? attendanceDate;
  final DateTime capturedAt;
  final DateTime? receivedAt;
  final double? latitude;
  final double? longitude;
  final double? gpsAccuracy;
  final AttendanceStatus status;
  final String syncStatus;

  bool get isPending => syncStatus == 'pending';

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: (json['id'] as num?)?.toInt(),
      clientUuid: json['client_uuid'] as String? ?? '',
      attendanceDate: json['attendance_date'] as String?,
      capturedAt:
          DateTime.tryParse(json['captured_at'] as String? ?? '') ??
          DateTime.now(),
      receivedAt: DateTime.tryParse(json['received_at'] as String? ?? ''),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num?)?.toDouble(),
      status: AttendanceStatus.fromApi(json['status'] as String?),
      syncStatus: json['sync_status'] as String? ?? 'synced',
    );
  }
}

/// Paramètres de l'entreprise (GET /settings), conservés localement
/// après la première connexion en ligne pour le marquage hors ligne.
class CompanySettings {
  const CompanySettings({
    required this.expectedArrivalTime,
    required this.lateToleranceMinutes,
    required this.workingDays,
    required this.companyLatitude,
    required this.companyLongitude,
    required this.allowedRadiusMeters,
  });

  final String expectedArrivalTime; // "08:00"
  final int lateToleranceMinutes;
  final List<int> workingDays;
  final double companyLatitude;
  final double companyLongitude;
  final int allowedRadiusMeters;

  factory CompanySettings.fromJson(Map<String, dynamic> json) {
    return CompanySettings(
      expectedArrivalTime: json['expected_arrival_time'] as String? ?? '08:00',
      lateToleranceMinutes:
          (json['late_tolerance_minutes'] as num?)?.toInt() ?? 10,
      workingDays:
          (json['working_days'] as List<dynamic>? ?? const [1, 2, 3, 4, 5])
              .map((e) => (e as num).toInt())
              .toList(),
      companyLatitude: (json['company_latitude'] as num?)?.toDouble() ?? 0,
      companyLongitude: (json['company_longitude'] as num?)?.toDouble() ?? 0,
      allowedRadiusMeters:
          (json['allowed_radius_meters'] as num?)?.toInt() ?? 100,
    );
  }

  Map<String, dynamic> toJson() => {
    'expected_arrival_time': expectedArrivalTime,
    'late_tolerance_minutes': lateToleranceMinutes,
    'working_days': workingDays,
    'company_latitude': companyLatitude,
    'company_longitude': companyLongitude,
    'allowed_radius_meters': allowedRadiusMeters,
  };
}

/// Présence capturée sur le téléphone, en attente d'envoi au serveur.
class PendingAttendance {
  const PendingAttendance({
    required this.clientUuid,
    required this.capturedAt,
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracy,
    required this.biometricVerified,
    required this.isMockLocation,
    this.state = PendingState.waiting,
  });

  final String clientUuid;
  final DateTime capturedAt;
  final double latitude;
  final double longitude;
  final double? gpsAccuracy;
  final bool biometricVerified;
  final bool isMockLocation;
  final PendingState state;

  Map<String, dynamic> toApiJson() => {
    'client_uuid': clientUuid,
    'captured_at': capturedAt.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'gps_accuracy': gpsAccuracy,
    'biometric_verified': biometricVerified,
    'is_mock_location': isMockLocation,
  };

  PendingAttendance copyWith({PendingState? state}) => PendingAttendance(
    clientUuid: clientUuid,
    capturedAt: capturedAt,
    latitude: latitude,
    longitude: longitude,
    gpsAccuracy: gpsAccuracy,
    biometricVerified: biometricVerified,
    isMockLocation: isMockLocation,
    state: state ?? this.state,
  );
}

enum PendingState { waiting, conflict }

/// Distance haversine en mètres (pure, testable sans GPS).
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a =
      sin(dLat / 2) * sin(dLat / 2) +
      cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a));
}

double _rad(double deg) => deg * pi / 180;

/// UUID v4 généré côté client (idempotence serveur par client_uuid).
String generateClientUuid([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Statut local estimé avant confirmation serveur (affichage hors ligne).
AttendanceStatus estimateLocalStatus(DateTime capturedAt, CompanySettings s) {
  final parts = s.expectedArrivalTime.split(':');
  final limit = DateTime(
    capturedAt.year,
    capturedAt.month,
    capturedAt.day,
    int.tryParse(parts.first) ?? 8,
    int.tryParse(parts.last) ?? 0,
  ).add(Duration(minutes: s.lateToleranceMinutes));
  return capturedAt.isAfter(limit)
      ? AttendanceStatus.late
      : AttendanceStatus.present;
}
