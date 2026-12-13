<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->string('country_code', 4)->nullable()->after('height_cm');
            $table->string('country', 120)->nullable()->after('country_code');
            $table->string('region', 120)->nullable()->after('country');
            $table->string('workplace_type', 120)->nullable()->after('region');
            $table->string('recorder_role', 120)->nullable()->after('workplace_type');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn([
                'country_code',
                'country',
                'region',
                'workplace_type',
                'recorder_role',
            ]);
        });
    }
};
