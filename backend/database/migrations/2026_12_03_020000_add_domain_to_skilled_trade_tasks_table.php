<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('skilled_trade_tasks', function (Blueprint $table): void {
            $table->string('domain', 24)->default('industrial')->after('id')->index();
        });
    }

    public function down(): void
    {
        Schema::table('skilled_trade_tasks', function (Blueprint $table): void {
            $table->dropColumn('domain');
        });
    }
};
