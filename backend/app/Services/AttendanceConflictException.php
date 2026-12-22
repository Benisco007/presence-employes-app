<?php

namespace App\Services;

use RuntimeException;

/**
 * Conflit de présence (HTTP 409) : doublon du jour ou client_uuid
 * appartenant déjà à un autre employé.
 */
class AttendanceConflictException extends RuntimeException {}
