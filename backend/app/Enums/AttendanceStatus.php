<?php

namespace App\Enums;

enum AttendanceStatus: string
{
    case Present = 'present';
    case Late = 'late';
    case Absent = 'absent';
    case Leave = 'leave';
    case ToVerify = 'to_verify';

    public function label(): string
    {
        return match ($this) {
            self::Present => 'Présent',
            self::Late => 'En retard',
            self::Absent => 'Absent',
            self::Leave => 'En congé',
            self::ToVerify => 'À vérifier',
        };
    }
}
