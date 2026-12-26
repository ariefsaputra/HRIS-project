<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\MySqlConnection;
use Illuminate\Support\Facades\DB;

/**
 * MariaDB sebelum 10.10 menambahkan ON UPDATE CURRENT_TIMESTAMP pada kolom
 * timestamp wajib yang pertama di setiap tabel, sehingga nilainya berubah
 * setiap kali baris diperbarui. AppServiceProvider mencegahnya untuk tabel
 * baru; migrasi ini memperbaiki tabel yang telanjur dibuat.
 */
return new class extends Migration
{
    public function up(): void
    {
        $connection = DB::connection();

        if (! $connection instanceof MySqlConnection || ! $connection->isMaria()) {
            return;
        }

        $columns = $connection->select(
            'SELECT table_name AS table_name, column_name AS column_name, column_type AS column_type '
            .'FROM information_schema.columns WHERE table_schema = DATABASE() '
            ."AND data_type = 'timestamp' AND is_nullable = 'NO' AND extra LIKE '%on update%'",
        );
        $grammar = $connection->getQueryGrammar();

        foreach ($columns as $column) {
            $connection->statement(sprintf(
                'ALTER TABLE %s MODIFY %s %s NOT NULL',
                $grammar->wrap($column->table_name),
                $grammar->wrap($column->column_name),
                $column->column_type,
            ));
        }
    }

    public function down(): void
    {
        // Perilaku otomatis yang dihapus tidak pernah dimaksudkan ada.
    }
};
