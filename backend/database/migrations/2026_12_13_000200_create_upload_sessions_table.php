<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('upload_sessions', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->uuid('clip_uuid')->index();
            $table->string('asset_type', 24);
            $table->string('storage_disk', 16)->default('local');
            $table->string('object_key', 255);
            $table->string('provider_upload_id', 255)->nullable();
            $table->unsignedBigInteger('total_bytes');
            $table->unsignedInteger('chunk_size');
            $table->json('uploaded_parts')->nullable();
            $table->char('expected_sha256', 64)->nullable();
            $table->string('status', 20)->default('pending')->index();
            $table->timestamp('expires_at')->index();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('upload_sessions');
    }
};
