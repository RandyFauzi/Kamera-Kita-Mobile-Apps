<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('admin_users', function (Blueprint $table): void {
            $table->id();
            $table->string('email')->unique();
            $table->string('password');
            $table->string('role', 24);
            $table->timestamps();
        });

        Schema::create('clips', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained()->restrictOnDelete();
            $table->uuid('uuid');
            $table->char('active_hash', 64);
            $table->boolean('synthetic')->default(false);
            $table->timestamp('received_at')->index();
            $table->unique(['user_id', 'uuid']);
        });

        Schema::create('clip_revisions', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('clip_id')->constrained()->restrictOnDelete();
            $table->char('hash', 64);
            $table->string('task_name');
            $table->boolean('narrated');
            $table->string('imu_status', 24);
            $table->unique(['clip_id', 'hash']);
        });

        Schema::create('qc_reviews', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('clip_revision_id')->constrained()->restrictOnDelete();
            $table->foreignId('admin_user_id')->constrained()->restrictOnDelete();
            $table->string('decision', 24);
            $table->text('reason')->nullable();
            $table->timestamp('created_at');
            $table->index(['clip_revision_id', 'id']);
        });

        Schema::create('audit_events', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('admin_user_id')->constrained()->restrictOnDelete();
            $table->string('action', 48);
            $table->string('subject_type', 32);
            $table->unsignedBigInteger('subject_id');
            $table->json('details');
            $table->timestamp('created_at');
        });
    }

    public function down(): void
    {
        foreach (['audit_events', 'qc_reviews', 'clip_revisions', 'clips', 'admin_users'] as $table) {
            Schema::dropIfExists($table);
        }
    }
};
