<?php

use Database\Seeders\IndustrialSkilledTradeTaskSeeder;
use Illuminate\Database\Migrations\Migration;

return new class extends Migration
{
    public function up(): void
    {
        (new IndustrialSkilledTradeTaskSeeder)->run();
    }

    public function down(): void
    {
        // Keep seeded tasks intact on rollback unless manually removed.
    }
};
