<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'expected_arrival_time',
    'late_tolerance_minutes',
    'working_days',
    'company_latitude',
    'company_longitude',
    'allowed_radius_meters',
])]
class CompanySetting extends Model
{
    /**
     * Valeurs par défaut de démonstration (coordonnées de Cotonou),
     * à ajuster par le Directeur dans les paramètres.
     *
     * @var array<string, mixed>
     */
    public const DEFAULTS = [
        'expected_arrival_time' => '08:00:00',
        'late_tolerance_minutes' => 10,
        'working_days' => [1, 2, 3, 4, 5],
        'company_latitude' => 6.3703,
        'company_longitude' => 2.3912,
        'allowed_radius_meters' => 100,
    ];

    protected function casts(): array
    {
        return [
            'late_tolerance_minutes' => 'integer',
            'working_days' => 'array',
            'company_latitude' => 'float',
            'company_longitude' => 'float',
            'allowed_radius_meters' => 'integer',
        ];
    }

    /**
     * Les paramètres de l'entreprise forment un singleton : une seule ligne,
     * créée avec les valeurs par défaut si elle n'existe pas encore.
     */
    public static function current(): self
    {
        return static::query()->firstOrCreate([], self::DEFAULTS);
    }
}
