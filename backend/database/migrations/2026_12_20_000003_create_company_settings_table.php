<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('company_settings', function (Blueprint $table) {
            $table->id();
            $table->time('expected_arrival_time')->default('08:00:00');
            $table->unsignedInteger('late_tolerance_minutes')->default(10);
            // Jours travaillés ISO-8601 : 1 = lundi ... 7 = dimanche.
            $table->json('working_days')->nullable();
            // Coordonnées de démonstration (Cotonou) tant que le Directeur
            // n'a pas réglé le périmètre réel de l'entreprise.
            $table->decimal('company_latitude', 10, 7)->nullable()->default(6.3703000);
            $table->decimal('company_longitude', 10, 7)->nullable()->default(2.3912000);
            $table->unsignedInteger('allowed_radius_meters')->default(100);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('company_settings');
    }
};
