<?php

namespace App\Services;

use App\Enums\AttendanceStatus;
use App\Models\Attendance;
use App\Models\CompanySetting;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Validation\ValidationException;

class AttendanceService
{
    /** Précision GPS maximale acceptée sans passer en « à vérifier » (mètres). */
    public const MAX_GPS_ACCURACY_METERS = 50;

    public function __construct(private GeofenceService $geofence) {}

    /**
     * Enregistre une présence (en ligne ou synchronisée hors ligne).
     *
     * @param  array<string, mixed>  $data  Données validées de la requête.
     * @return array{attendance: Attendance, created: bool}
     *
     * @throws ValidationException Hors périmètre GPS (422).
     * @throws AttendanceConflictException Doublon (409).
     */
    public function record(User $user, array $data): array
    {
        // Idempotence : même client_uuid renvoyé par la synchronisation.
        $existing = Attendance::query()
            ->where('client_uuid', $data['client_uuid'])
            ->first();

        if ($existing !== null) {
            if ($existing->user_id !== $user->id) {
                throw new AttendanceConflictException(
                    'Cet identifiant de présence est déjà utilisé par un autre employé.'
                );
            }

            return ['attendance' => $existing, 'created' => false];
        }

        $settings = CompanySetting::current();
        $capturedAt = CarbonImmutable::parse($data['captured_at'])
            ->setTimezone(config('app.timezone'));
        $attendanceDate = $capturedAt->toDateString();

        $alreadyRecorded = Attendance::query()
            ->where('user_id', $user->id)
            ->whereDate('attendance_date', $attendanceDate)
            ->exists();

        if ($alreadyRecorded) {
            throw new AttendanceConflictException(
                'Votre présence est déjà enregistrée pour aujourd\'hui.'
            );
        }

        $this->assertWithinGeofence($settings, (float) $data['latitude'], (float) $data['longitude']);

        $attendance = Attendance::create([
            'client_uuid' => $data['client_uuid'],
            'user_id' => $user->id,
            'attendance_date' => $attendanceDate,
            'captured_at' => $capturedAt,
            'received_at' => now(),
            'latitude' => $data['latitude'],
            'longitude' => $data['longitude'],
            'gps_accuracy' => $data['gps_accuracy'] ?? null,
            'biometric_verified' => true,
            'is_mock_location' => (bool) ($data['is_mock_location'] ?? false),
            'status' => $this->determineStatus($settings, $capturedAt, $data),
            'sync_status' => 'synced',
        ]);

        return ['attendance' => $attendance, 'created' => true];
    }

    private function assertWithinGeofence(CompanySetting $settings, float $latitude, float $longitude): void
    {
        if ($settings->company_latitude === null || $settings->company_longitude === null) {
            return;
        }

        $distance = $this->geofence->distanceInMeters(
            $latitude,
            $longitude,
            (float) $settings->company_latitude,
            (float) $settings->company_longitude,
        );

        if ($distance > $settings->allowed_radius_meters) {
            throw ValidationException::withMessages([
                'latitude' => [
                    'Vous êtes en dehors du périmètre autorisé de l\'entreprise '
                    .'(distance estimée : '.(int) round($distance).' m, '
                    .'rayon autorisé : '.$settings->allowed_radius_meters.' m).',
                ],
            ]);
        }
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function determineStatus(
        CompanySetting $settings,
        CarbonImmutable $capturedAt,
        array $data,
    ): AttendanceStatus {
        $now = CarbonImmutable::now(config('app.timezone'));
        $gpsAccuracy = $data['gps_accuracy'] ?? null;
        $workingDays = array_map('intval', $settings->working_days ?? [1, 2, 3, 4, 5]);

        $needsVerification =
            (bool) ($data['is_mock_location'] ?? false)
            || $gpsAccuracy === null
            || (float) $gpsAccuracy > self::MAX_GPS_ACCURACY_METERS
            || $capturedAt->greaterThan($now->addMinutes(5))
            || $capturedAt->lessThan($now->subDays(7))
            || ! in_array($capturedAt->isoWeekday(), $workingDays, true);

        if ($needsVerification) {
            return AttendanceStatus::ToVerify;
        }

        $deadline = $capturedAt
            ->setTimeFromTimeString(substr((string) $settings->expected_arrival_time, 0, 8))
            ->addMinutes((int) $settings->late_tolerance_minutes);

        return $capturedAt->greaterThan($deadline)
            ? AttendanceStatus::Late
            : AttendanceStatus::Present;
    }
}
