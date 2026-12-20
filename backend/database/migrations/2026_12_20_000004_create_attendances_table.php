<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('attendances', function (Blueprint $table) {
            $table->id();
            // UUID généré par Flutter : clé d'idempotence de la synchronisation.
            $table->uuid('client_uuid')->unique();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('attendance_date');
            // captured_at : heure du marquage sur le téléphone.
            // received_at : heure de réception par le serveur.
            $table->dateTime('captured_at');
            $table->dateTime('received_at');
            $table->decimal('latitude', 10, 7);
            $table->decimal('longitude', 10, 7);
            $table->decimal('gps_accuracy', 10, 2)->nullable();
            // L'empreinte est vérifiée localement par Android : le serveur ne
            // reçoit que ce booléen, jamais de donnée biométrique.
            $table->boolean('biometric_verified')->default(false);
            $table->boolean('is_mock_location')->default(false);
            $table->string('status');
            $table->string('sync_status')->default('synced');
            $table->timestamps();

            $table->unique(['user_id', 'attendance_date']);
            $table->index('attendance_date');
            $table->index('status');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('attendances');
    }
};
