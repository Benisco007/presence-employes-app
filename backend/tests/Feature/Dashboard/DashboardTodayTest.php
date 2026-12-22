<?php

namespace Tests\Feature\Dashboard;

use App\Enums\AttendanceStatus;
use App\Enums\UserRole;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\Feature\Concerns\CreatesAttendances;
use Tests\TestCase;

class DashboardTodayTest extends TestCase
{
    use CreatesAttendances;
    use RefreshDatabase;

    public function test_guest_is_rejected(): void
    {
        $this->getJson('/api/v1/dashboard/today')->assertUnauthorized();
    }

    public function test_employee_role_is_forbidden(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Employee]));

        $this->getJson('/api/v1/dashboard/today')
            ->assertForbidden()
            ->assertJsonPath('message', 'Accès réservé au Responsable / RH et au Directeur.');
    }

    public function test_manager_gets_today_counts_by_status(): void
    {
        $this->travelTo(Carbon::parse('2026-12-21 09:00:00'));

        $statuses = [
            AttendanceStatus::Present,
            AttendanceStatus::Present,
            AttendanceStatus::Late,
            AttendanceStatus::Absent,
            AttendanceStatus::Leave,
            AttendanceStatus::ToVerify,
        ];

        foreach ($statuses as $status) {
            $this->makeAttendance(User::factory()->create(), '2026-12-21', $status);
        }

        // Une présence d'hier ne doit pas être comptée.
        $this->makeAttendance(User::factory()->create(), '2026-12-20', AttendanceStatus::Late);

        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->getJson('/api/v1/dashboard/today')
            ->assertOk()
            ->assertExactJson(['data' => [
                'present' => 2,
                'late' => 1,
                'absent' => 1,
                'on_leave' => 1,
                'to_verify' => 1,
            ]]);
    }

    public function test_director_gets_zeros_when_nothing_was_recorded(): void
    {
        $this->travelTo(Carbon::parse('2026-12-21 09:00:00'));

        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Director]));

        $this->getJson('/api/v1/dashboard/today')
            ->assertOk()
            ->assertExactJson(['data' => [
                'present' => 0,
                'late' => 0,
                'absent' => 0,
                'on_leave' => 0,
                'to_verify' => 0,
            ]]);
    }
}
