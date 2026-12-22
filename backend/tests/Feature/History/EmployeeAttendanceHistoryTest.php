<?php

namespace Tests\Feature\History;

use App\Enums\AttendanceStatus;
use App\Enums\UserRole;
use App\Models\Attendance;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class EmployeeAttendanceHistoryTest extends TestCase
{
    use RefreshDatabase;

    private function makeAttendance(
        User $user,
        string $date,
        AttendanceStatus $status = AttendanceStatus::Present,
    ): Attendance {
        return Attendance::create([
            'client_uuid' => (string) Str::uuid(),
            'user_id' => $user->id,
            'attendance_date' => $date,
            'captured_at' => $date.' 07:58:00',
            'received_at' => $date.' 07:58:04',
            'latitude' => 6.3703,
            'longitude' => 2.3912,
            'gps_accuracy' => 12.5,
            'biometric_verified' => true,
            'is_mock_location' => false,
            'status' => $status,
        ]);
    }

    public function test_guest_is_rejected(): void
    {
        $employee = User::factory()->create();

        $this->getJson("/api/v1/employees/{$employee->id}/attendances")
            ->assertUnauthorized();
    }

    public function test_employee_role_is_forbidden(): void
    {
        $employee = User::factory()->create(['role' => UserRole::Employee]);
        $other = User::factory()->create(['role' => UserRole::Employee]);

        Sanctum::actingAs($employee);

        $this->getJson("/api/v1/employees/{$other->id}/attendances")
            ->assertForbidden()
            ->assertJsonPath('message', 'Accès réservé au Responsable / RH et au Directeur.');
    }

    public function test_manager_sees_only_the_requested_employee_newest_first(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $employee = User::factory()->create(['role' => UserRole::Employee]);
        $other = User::factory()->create(['role' => UserRole::Employee]);

        $this->makeAttendance($employee, '2026-12-14');
        $this->makeAttendance($employee, '2026-12-16', AttendanceStatus::Late);
        $this->makeAttendance($other, '2026-12-15');

        Sanctum::actingAs($manager);

        $this->getJson("/api/v1/employees/{$employee->id}/attendances")
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.attendance_date', '2026-12-16')
            ->assertJsonPath('data.0.status', 'late')
            ->assertJsonPath('data.1.attendance_date', '2026-12-14')
            ->assertJsonPath('meta.current_page', 1)
            ->assertJsonPath('meta.last_page', 1)
            ->assertJsonPath('meta.total', 2);
    }

    public function test_director_is_allowed_and_dates_filter_the_list(): void
    {
        $director = User::factory()->create(['role' => UserRole::Director]);
        $employee = User::factory()->create(['role' => UserRole::Employee]);

        $this->makeAttendance($employee, '2026-12-01');
        $this->makeAttendance($employee, '2026-12-10');
        $this->makeAttendance($employee, '2026-12-20');

        Sanctum::actingAs($director);

        $this->getJson("/api/v1/employees/{$employee->id}/attendances?from=2026-12-05&to=2026-12-15")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.attendance_date', '2026-12-10')
            ->assertJsonPath('meta.total', 1);
    }

    public function test_end_date_before_start_date_is_rejected(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $employee = User::factory()->create();

        Sanctum::actingAs($manager);

        $this->getJson("/api/v1/employees/{$employee->id}/attendances?from=2026-12-10&to=2026-12-01")
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['to']);
    }

    public function test_unknown_employee_returns_404(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);

        Sanctum::actingAs($manager);

        $this->getJson('/api/v1/employees/999999/attendances')
            ->assertNotFound();
    }
}