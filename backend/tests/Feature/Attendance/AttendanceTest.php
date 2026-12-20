<?php

namespace Tests\Feature\Attendance;

use App\Models\Attendance;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AttendanceTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();

        // Lundi 21 décembre 2026, 09:00 à Porto-Novo : jour travaillé.
        $this->travelTo(CarbonImmutable::parse('2026-12-21 09:00:00', 'Africa/Porto-Novo'));

        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    private function payload(array $overrides = []): array
    {
        return array_merge([
            'client_uuid' => (string) Str::uuid(),
            'captured_at' => '2026-12-21T07:58:00+01:00',
            'latitude' => 6.3703,
            'longitude' => 2.3912,
            'gps_accuracy' => 12.5,
            'biometric_verified' => true,
            'is_mock_location' => false,
        ], $overrides);
    }

    public function test_attendance_on_time_is_present(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.status', 'present')
            ->assertJsonPath('data.attendance_date', '2026-12-21')
            ->assertJsonPath('data.captured_at', '2026-12-21T07:58:00+01:00')
            ->assertJsonPath('data.sync_status', 'synced')
            ->assertJsonPath('data.user_id', $this->user->id);

        $this->assertDatabaseCount('attendances', 1);
    }

    public function test_attendance_after_tolerance_is_late(): void
    {
        // Arrivée prévue 08:00 + tolérance 10 min : 08:11 est en retard.
        $this->postJson('/api/v1/attendances', $this->payload([
            'captured_at' => '2026-12-21T08:11:00+01:00',
        ]))->assertCreated()->assertJsonPath('data.status', 'late');
    }

    public function test_attendance_outside_geofence_is_rejected(): void
    {
        // Environ 1,1 km au nord du périmètre de démonstration (rayon 100 m).
        $this->postJson('/api/v1/attendances', $this->payload([
            'latitude' => 6.3803,
        ]))->assertUnprocessable()->assertJsonValidationErrors('latitude');

        $this->assertDatabaseCount('attendances', 0);
    }

    public function test_attendance_without_biometric_validation_is_rejected(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload([
            'biometric_verified' => false,
        ]))->assertUnprocessable()->assertJsonValidationErrors('biometric_verified');

        $this->assertDatabaseCount('attendances', 0);
    }

    public function test_second_attendance_same_day_with_other_uuid_conflicts(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload())->assertCreated();

        $this->postJson('/api/v1/attendances', $this->payload([
            'captured_at' => '2026-12-21T08:05:00+01:00',
        ]))->assertConflict();

        $this->assertDatabaseCount('attendances', 1);
    }

    public function test_resending_same_client_uuid_is_idempotent(): void
    {
        $payload = $this->payload();

        $first = $this->postJson('/api/v1/attendances', $payload)->assertCreated();

        $this->postJson('/api/v1/attendances', $payload)
            ->assertOk()
            ->assertJsonPath('data.id', $first->json('data.id'));

        $this->assertDatabaseCount('attendances', 1);
    }

    public function test_client_uuid_of_another_user_conflicts(): void
    {
        $payload = $this->payload();
        $this->postJson('/api/v1/attendances', $payload)->assertCreated();

        Sanctum::actingAs(User::factory()->create());

        $this->postJson('/api/v1/attendances', $payload)->assertConflict();

        $this->assertDatabaseCount('attendances', 1);
    }

    public function test_mock_location_is_to_verify(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload([
            'is_mock_location' => true,
        ]))->assertCreated()->assertJsonPath('data.status', 'to_verify');
    }

    public function test_insufficient_gps_accuracy_is_to_verify(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload([
            'gps_accuracy' => 80,
        ]))->assertCreated()->assertJsonPath('data.status', 'to_verify');
    }

    public function test_missing_gps_accuracy_is_to_verify(): void
    {
        $this->postJson('/api/v1/attendances', $this->payload([
            'gps_accuracy' => null,
        ]))->assertCreated()->assertJsonPath('data.status', 'to_verify');
    }

    public function test_today_returns_null_then_attendance(): void
    {
        $this->getJson('/api/v1/attendances/today')
            ->assertOk()
            ->assertJsonPath('data', null);

        $this->postJson('/api/v1/attendances', $this->payload())->assertCreated();

        $this->getJson('/api/v1/attendances/today')
            ->assertOk()
            ->assertJsonPath('data.attendance_date', '2026-12-21')
            ->assertJsonPath('data.status', 'present');
    }

    public function test_history_is_filtered_and_paginated(): void
    {
        foreach ([
            ['2026-12-17', 'present'],
            ['2026-12-18', 'late'],
            ['2026-12-21', 'present'],
        ] as [$date, $status]) {
            Attendance::create([
                'client_uuid' => (string) Str::uuid(),
                'user_id' => $this->user->id,
                'attendance_date' => $date,
                'captured_at' => $date.' 07:58:00',
                'received_at' => $date.' 07:58:04',
                'latitude' => 6.3703,
                'longitude' => 2.3912,
                'gps_accuracy' => 10,
                'biometric_verified' => true,
                'status' => $status,
            ]);
        }
        // Présence d'un autre employé : ne doit pas apparaître.
        Attendance::create([
            'client_uuid' => (string) Str::uuid(),
            'user_id' => User::factory()->create()->id,
            'attendance_date' => '2026-12-21',
            'captured_at' => '2026-12-21 07:58:00',
            'received_at' => '2026-12-21 07:58:04',
            'latitude' => 6.3703,
            'longitude' => 2.3912,
            'gps_accuracy' => 10,
            'biometric_verified' => true,
            'status' => 'present',
        ]);

        $this->getJson('/api/v1/attendances/history')
            ->assertOk()
            ->assertJsonPath('meta.total', 3)
            ->assertJsonPath('meta.current_page', 1);

        $this->getJson('/api/v1/attendances/history?status=late')
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.attendance_date', '2026-12-18');

        $this->getJson('/api/v1/attendances/history?from=2026-12-18&to=2026-12-21')
            ->assertOk()
            ->assertJsonPath('meta.total', 2);
    }
}
