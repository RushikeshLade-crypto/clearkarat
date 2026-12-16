<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Database-level guarantee: once a gold transaction is approved by both parties,
 * its sealed fields can never be updated and the row can never be deleted -
 * not even by someone with direct database access through the app's user.
 * The only column that may change is superseded_by_id (set when an amendment is approved).
 */
return new class extends Migration
{
    private const SEALED = [
        'code', 'jeweller_id', 'karigar_id', 'job_order_id', 'type', 'status', 'gross_mg', 'fineness',
        'fine_mg', 'wastage_mg', 'allowed_wastage_mg', 'balance_effect_mg', 'reverses_id', 'amends_id', 'notes',
        'created_by', 'approved_by', 'approved_at', 'sequence', 'prev_hash', 'entry_hash',
    ];

    public function up(): void
    {
        $driver = DB::connection()->getDriverName();

        if ($driver === 'pgsql') {
            $changed = implode(' OR ', array_map(fn ($c) => "NEW.{$c} IS DISTINCT FROM OLD.{$c}", self::SEALED));
            DB::unprepared(<<<SQL
                CREATE OR REPLACE FUNCTION ck_protect_approved() RETURNS trigger AS \$\$
                BEGIN
                    IF TG_OP = 'DELETE' THEN
                        IF OLD.status = 'approved' THEN
                            RAISE EXCEPTION 'Approved gold transactions cannot be deleted';
                        END IF;
                        RETURN OLD;
                    END IF;
                    IF OLD.status = 'approved' AND ({$changed}) THEN
                        RAISE EXCEPTION 'Approved gold transactions are immutable';
                    END IF;
                    RETURN NEW;
                END;
                \$\$ LANGUAGE plpgsql;

                CREATE TRIGGER ck_protect_approved_trg
                BEFORE UPDATE OR DELETE ON gold_transactions
                FOR EACH ROW EXECUTE FUNCTION ck_protect_approved();
            SQL);
        } elseif ($driver === 'sqlite') {
            $changed = implode(' OR ', array_map(fn ($c) => "NEW.{$c} IS NOT OLD.{$c}", self::SEALED));
            DB::unprepared(<<<SQL
                CREATE TRIGGER ck_protect_approved_update BEFORE UPDATE ON gold_transactions
                WHEN OLD.status = 'approved' AND ({$changed})
                BEGIN SELECT RAISE(ABORT, 'Approved gold transactions are immutable'); END;
            SQL);
            DB::unprepared(<<<SQL
                CREATE TRIGGER ck_protect_approved_delete BEFORE DELETE ON gold_transactions
                WHEN OLD.status = 'approved'
                BEGIN SELECT RAISE(ABORT, 'Approved gold transactions cannot be deleted'); END;
            SQL);
        }
        // MySQL: rely on the model guard in GoldTransaction (PostgreSQL is the production target).
    }

    public function down(): void
    {
        $driver = DB::connection()->getDriverName();
        if ($driver === 'pgsql') {
            DB::unprepared('DROP TRIGGER IF EXISTS ck_protect_approved_trg ON gold_transactions; DROP FUNCTION IF EXISTS ck_protect_approved();');
        } elseif ($driver === 'sqlite') {
            DB::unprepared('DROP TRIGGER IF EXISTS ck_protect_approved_update; DROP TRIGGER IF EXISTS ck_protect_approved_delete;');
        }
    }
};
