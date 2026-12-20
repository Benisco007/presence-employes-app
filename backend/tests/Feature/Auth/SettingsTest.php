<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SettingsTest extends TestCase
{
    use RefreshDatabase;

    public function test_any_connected_user_can_read_settings(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/v1/settings')
            ->assertOk()
            ->assertJsonPath('data.expected_arrival_time', '08:00')
            ->assertJsonPath('data.late_tolerance_minutes', 10)
            ->assertJsonPath('data.working_days', [1, 2, 3, 4, 5])
            ->assertJsonPath('data.company_latitude', 6.3703)
            ->assertJsonPath('data.company_longitude', 2.3912)
            ->assertJsonPath('data.allowed_radius_meters', 100);
    }

    public function test_director_can_update_settings(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());

        $this->putJson('/api/v1/settings', [
            'expected_arrival_time' => '07:30',
            'late_tolerance_minutes' => 15,
            'working_days' => [1, 2, 3, 4, 5, 6],
            'company_latitude' => 6.4969,
            'company_longitude' => 2.6289,
            'allowed_radius_meters' => 150,
        ])->assertOk()
            ->assertJsonPath('data.expected_arrival_time', '07:30')
            ->assertJsonPath('data.late_tolerance_minutes', 15)
            ->assertJsonPath('data.working_days', [1, 2, 3, 4, 5, 6])
            ->assertJsonPath('data.allowed_radius_meters', 150);

        $this->getJson('/api/v1/settings')
            ->assertOk()
            ->assertJsonPath('data.expected_arrival_time', '07:30');
    }

    public function test_employee_cannot_update_settings(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->putJson('/api/v1/settings', [
            'expected_arrival_time' => '09:00',
        ])->assertForbidden();
    }

    public function test_manager_cannot_update_settings(): void
    {
        Sanctum::actingAs(User::factory()->manager()->create());

        $this->putJson('/api/v1/settings', [
            'allowed_radius_meters' => 500,
        ])->assertForbidden();
    }

    public function test_settings_validation_rejects_invalid_values(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());

        $this->putJson('/api/v1/settings', [
            'expected_arrival_time' => '8h00',
            'late_tolerance_minutes' => 999,
            'working_days' => [1, 1, 9],
            'company_latitude' => 120,
            'allowed_radius_meters' => 5,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors([
                'expected_arrival_time',
                'late_tolerance_minutes',
                'working_days.1',
                'working_days.2',
                'company_latitude',
                'allowed_radius_meters',
            ]);
    }
}
