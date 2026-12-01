<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('purchase_histories')) {
            return;
        }

        Schema::table('purchase_histories', function (Blueprint $table) {
            if (! Schema::hasColumn('purchase_histories', 'budget_usd')) {
                $table->decimal('budget_usd', 12, 2)->nullable()->after('total');
            }
            if (! Schema::hasColumn('purchase_histories', 'session_spent_usd')) {
                $table->decimal('session_spent_usd', 12, 2)->nullable()->after('budget_usd');
            }
        });
    }

    public function down(): void
    {
        if (! Schema::hasTable('purchase_histories')) {
            return;
        }

        Schema::table('purchase_histories', function (Blueprint $table) {
            if (Schema::hasColumn('purchase_histories', 'session_spent_usd')) {
                $table->dropColumn('session_spent_usd');
            }
            if (Schema::hasColumn('purchase_histories', 'budget_usd')) {
                $table->dropColumn('budget_usd');
            }
        });
    }
};
