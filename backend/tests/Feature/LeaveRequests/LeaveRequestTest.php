<?php

namespace Tests\Feature\LeaveRequests;

use App\Models\Department;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class LeaveRequestTest extends TestCase
{
    use RefreshDatabase;

    public function test_employee_can_create_request_but_cannot_overlap(): void
    {
        $employee = User::factory()->create();
        Sanctum::actingAs($employee);

        $payload = [
            'type' => 'leave',
            'start_date' => '2027-01-10',
            'end_date' => '2027-01-12',
            'reason' => 'Congé familial',
        ];

        $this->postJson('/api/v1/requests', $payload)
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending');

        $this->postJson('/api/v1/requests', [
            ...$payload,
            'start_date' => '2027-01-12',
            'end_date' => '2027-01-14',
        ])->assertStatus(409);
    }

    public function test_manager_cannot_approve_own_request(): void
    {
        $manager = User::factory()->manager()->create();
        Sanctum::actingAs($manager);

        $request = $this->postJson('/api/v1/requests', [
            'type' => 'absence',
            'start_date' => '2027-02-10',
            'end_date' => '2027-02-11',
            'reason' => 'Rendez-vous',
        ]);
        $id = $request->json('data.id');

        $this->postJson("/api/v1/requests/{$id}/approve")->assertForbidden();
    }

    public function test_director_can_approve_and_rejection_requires_comment(): void
    {
        $department = Department::create(['name' => 'RH']);
        $employee = User::factory()->create(['department_id' => $department->id]);
        $director = User::factory()->director()->create();

        Sanctum::actingAs($employee);
        $created = $this->postJson('/api/v1/requests', [
            'type' => 'justification',
            'start_date' => '2027-03-10',
            'end_date' => '2027-03-10',
            'reason' => 'Justificatif médical',
        ]);
        $id = $created->json('data.id');

        Sanctum::actingAs($director);
        $this->postJson("/api/v1/requests/{$id}/reject", [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('comment');

        $this->postJson("/api/v1/requests/{$id}/reject", ['comment' => 'Document incomplet'])
            ->assertOk()
            ->assertJsonPath('data.status', 'rejected');

        $this->assertDatabaseHas('notifications', ['notifiable_id' => $employee->id]);
    }

    public function test_team_list_excludes_the_manager_own_request(): void
    {
        $department = Department::create(['name' => 'Opérations']);
        $manager = User::factory()->manager()->create(['department_id' => $department->id]);
        $employee = User::factory()->create(['department_id' => $department->id]);

        Sanctum::actingAs($manager);
        $own = $this->postJson('/api/v1/requests', [
            'type' => 'leave',
            'start_date' => '2027-04-10',
            'end_date' => '2027-04-11',
            'reason' => 'Congé',
        ])->json('data.id');

        Sanctum::actingAs($employee);
        $employeeRequest = $this->postJson('/api/v1/requests', [
            'type' => 'absence',
            'start_date' => '2027-04-12',
            'end_date' => '2027-04-12',
            'reason' => 'Absence',
        ])->json('data.id');

        Sanctum::actingAs($manager);
        $response = $this->getJson('/api/v1/requests/team');
        $ids = collect($response->json('data'))->pluck('id')->all();

        $response->assertOk();
        $this->assertNotContains($own, $ids);
        $this->assertContains($employeeRequest, $ids);
    }

    public function test_deactivated_account_cannot_use_leave_routes(): void
    {
        $employee = User::factory()->inactive()->create();
        Sanctum::actingAs($employee);

        $this->getJson('/api/v1/requests')->assertForbidden();
    }
}
