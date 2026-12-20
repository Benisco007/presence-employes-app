<?php

namespace App\Enums;

enum UserRole: string
{
    case Employee = 'employee';
    case Manager = 'manager';
    case Director = 'director';

    public function label(): string
    {
        return match ($this) {
            self::Employee => 'Employé',
            self::Manager => 'Responsable / RH',
            self::Director => 'Directeur',
        };
    }
}
