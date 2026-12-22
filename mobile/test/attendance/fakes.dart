import 'dart:async';

import 'package:presence_employes/core/services/biometric_service.dart';
import 'package:presence_employes/core/services/connectivity_service.dart';
import 'package:presence_employes/core/services/location_service.dart';
import 'package:presence_employes/core/storage/local_database.dart';
import 'package:presence_employes/features/attendance/data/attendance_repository.dart';
import 'package:presence_employes/features/attendance/domain/attendance.dart';

const testSettings = CompanySettings(
  expectedArrivalTime: '08:00',
  lateToleranceMinutes: 10,
  workingDays: [1, 2, 3, 4, 5],
  companyLatitude: 6.3703,
  companyLongitude: 2.3912,
  allowedRadiusMeters: 100,
);

/// File locale en mémoire pour les tests (pas de libsqlite3 dans la VM).
class MemoryStore implements LocalAttendanceStore {
  final List<PendingAttendance> items = [];
  CompanySettings? settings;

  @override
  Future<void> enqueue(PendingAttendance pending) async {
    items.removeWhere((e) => e.clientUuid == pending.clientUuid);
    items.add(pending);
  }

  @override
  Future<List<PendingAttendance>> pendingList() async => List.of(items);

  @override
  Future<PendingAttendance?> pendingForDay(DateTime day) async {
    for (final item in items) {
      final c = item.capturedAt;
      if (c.year == day.year && c.month == day.month && c.day == day.day) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> removePending(String clientUuid) async =>
      items.removeWhere((e) => e.clientUuid == clientUuid);

  @override
  Future<void> markConflict(String clientUuid) async {
    final i = items.indexWhere((e) => e.clientUuid == clientUuid);
    if (i >= 0) items[i] = items[i].copyWith(state: PendingState.conflict);
  }

  @override
  Future<void> cacheSettings(CompanySettings value) async => settings = value;

  @override
  Future<CompanySettings?> cachedSettings() async => settings;

  Future<void> close() async {}
}

MemoryStore memoryDatabase() => MemoryStore();

class FakeRepository implements AttendanceRepository {
  AttendanceRecord? todayRecord;
  CompanySettings settingsValue = testSettings;
  SubmitResult submitResult = SubmitSynced(
    AttendanceRecord(
      clientUuid: 'uuid-serveur',
      capturedAt: DateTime(2026, 12, 21, 7, 58),
      status: AttendanceStatus.present,
    ),
  );
  int submitCalls = 0;
  HistoryResult historyValue = const HistoryResult(
    records: [],
    currentPage: 1,
    lastPage: 1,
  );
  bool throwOnRead = false;

  @override
  Future<AttendanceRecord?> today() async {
    if (throwOnRead) throw Exception('hors ligne');
    return todayRecord;
  }

  @override
  Future<CompanySettings> settings() async {
    if (throwOnRead) throw Exception('hors ligne');
    return settingsValue;
  }

  @override
  Future<SubmitResult> submit(PendingAttendance pending) async {
    submitCalls++;
    return submitResult;
  }

  @override
  Future<HistoryResult> history({
    DateTime? from,
    DateTime? to,
    AttendanceStatus? status,
    int page = 1,
  }) async {
    if (throwOnRead) throw Exception('hors ligne');
    return historyValue;
  }
}

class FakeLocation implements LocationProvider {
  FakeLocation(this.result);
  LocationResult result;

  @override
  Future<LocationResult> currentPosition() async => result;
}

LocationOk insidePosition() => const LocationOk(
  GpsPosition(
    latitude: 6.3705,
    longitude: 2.3913,
    accuracyMeters: 12,
    isMockLocation: false,
  ),
);

LocationOk outsidePosition() => const LocationOk(
  GpsPosition(
    latitude: 6.3800,
    longitude: 2.3912,
    accuracyMeters: 12,
    isMockLocation: false,
  ),
);

class FakeBiometric implements BiometricAuthenticator {
  FakeBiometric(this.result);
  BiometricResult result;

  @override
  Future<BiometricResult> authenticate() async => result;
}

class FakeConnectivity implements ConnectivityChecker {
  FakeConnectivity(this.online);
  bool online;
  final _controller = StreamController<bool>.broadcast();

  @override
  Future<bool> get isOnline async => online;

  @override
  Stream<bool> get onStatusChanged => _controller.stream;

  void emit(bool value) {
    online = value;
    _controller.add(value);
  }
}

PendingAttendance samplePending({String uuid = 'uuid-1'}) => PendingAttendance(
  clientUuid: uuid,
  capturedAt: DateTime(2026, 12, 21, 7, 58),
  latitude: 6.3705,
  longitude: 2.3913,
  gpsAccuracy: 12,
  biometricVerified: true,
  isMockLocation: false,
);
