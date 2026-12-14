<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('upload_sessions', function (Blueprint $table): void {
            $table->text('provider_upload_id')->nullable()->change();
        });
    }

    public function down(): void
    {
        Schema::table('upload_sessions', function (Blueprint $table): void {
            $table->string('provider_upload_id', 255)->nullable()->change();
        });
    }
};
