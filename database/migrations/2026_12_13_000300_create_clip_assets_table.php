<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('clip_assets', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('clip_revision_id')->constrained()->cascadeOnDelete();
            $table->string('asset_type', 24)->index();
            $table->string('storage_disk', 16)->default('local');
            $table->string('object_key', 255);
            $table->unsignedBigInteger('size_bytes')->default(0);
            $table->char('sha256', 64)->nullable()->index();
            $table->decimal('duration_seconds', 10, 2)->nullable();
            $table->string('resolution', 24)->nullable();
            $table->decimal('fps', 6, 2)->nullable();
            $table->timestamp('created_at')->useCurrent();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('clip_assets');
    }
};
