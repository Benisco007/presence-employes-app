<?php

namespace Tests\Feature\Employees;

use App\Models\Department;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class EmployeeTest extends TestCase
{
    use RefreshDatabase;

    public function test_director_can_create_employee_with_department_and_role(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());
        $department = Department::create(['name' => 'Finance']);

        $this->postJson('/api/v1/employees', [
            'name' => 'Alice Martin',
            'email' => 'alice@example.com',
            'phone' => '0600000000',
            'role' => 'employee',
            'department_id' => $department->id,
            'password' => 'password123',
        ])
            ->assertCreated()
            ->assertJsonPath('data.name', 'Alice Martin')
            ->assertJsonPath('data.role', 'employee')
            ->assertJsonPath('data.department.name', 'Finance')
            ->assertJsonStructure(['data' => ['matricule']]);

        $this->assertDatabaseHas('users', ['email' => 'alice@example.com', 'is_active' => true]);
    }

    public function test_non_director_cannot_manage_employees(): void
    {
        Sanctum::actingAs(User::factory()->manager()->create());

        $this->postJson('/api/v1/employees', [
            'name' => 'Alice',
            'email' => 'alice@example.com',
            'role' => 'employee',
            'password' => 'password123',
        ])->assertForbidden();
    }

    public function test_director_can_update_deactivate_and_activate_employee(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());
        $employee = User::factory()->create();

        $this->putJson("/api/v1/employees/{$employee->id}", [
            'name' => 'Nom modifié',
            'role' => 'manager',
        ])->assertOk()->assertJsonPath('data.name', 'Nom modifié');

        $this->patchJson("/api/v1/employees/{$employee->id}/deactivate")
            ->assertOk()->assertJsonPath('data.is_active', false);
        $this->patchJson("/api/v1/employees/{$employee->id}/activate")
            ->assertOk()->assertJsonPath('data.is_active', true);
    }

    public function test_employee_search_and_department_filters(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());
        $department = Department::create(['name' => 'Comptabilité']);
        User::factory()->create(['name' => 'Alice Finance', 'department_id' => $department->id]);
        User::factory()->create(['name' => 'Bob Technique']);

        $this->getJson('/api/v1/employees?search=Alice&department_id='.$department->id)
            ->assertOk()
            ->assertJsonCount(1, 'data');
    }
}
