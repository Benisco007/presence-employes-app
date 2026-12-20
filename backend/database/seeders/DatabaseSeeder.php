<?php

namespace Database\Seeders;

use App\Enums\UserRole;
use App\Models\CompanySetting;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class DatabaseSeeder extends Seeder
{
    /**
     * Données de démonstration : paramètres par défaut et un compte par rôle.
     * Idempotent : relancer le seeder ne crée pas de doublons.
     */
    public function run(): void
    {
        CompanySetting::current();

        $departments = collect(['Direction', 'Ressources humaines', 'Comptabilité'])
            ->mapWithKeys(function (string $name) {
                $id = DB::table('departments')->where('name', $name)->value('id');

                if ($id === null) {
                    $id = DB::table('departments')->insertGetId([
                        'name' => $name,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                }

                return [$name => (int) $id];
            });

        $demoUsers = [
            [
                'name' => 'Directeur Démo',
                'email' => 'directeur@entreprise.example',
                'matricule' => 'DIR-001',
                'role' => UserRole::Director,
                'department' => 'Direction',
            ],
            [
                'name' => 'Responsable RH Démo',
                'email' => 'rh@entreprise.example',
                'matricule' => 'RH-001',
                'role' => UserRole::Manager,
                'department' => 'Ressources humaines',
            ],
            [
                'name' => 'Employé Démo',
                'email' => 'employe@entreprise.example',
                'matricule' => 'EMP-001',
                'role' => UserRole::Employee,
                'department' => 'Comptabilité',
            ],
        ];

        foreach ($demoUsers as $demoUser) {
            User::updateOrCreate(
                ['email' => $demoUser['email']],
                [
                    'name' => $demoUser['name'],
                    'password' => 'password',
                    'matricule' => $demoUser['matricule'],
                    'role' => $demoUser['role'],
                    'department_id' => $departments[$demoUser['department']],
                    'is_active' => true,
                ],
            );
        }
    }
}
