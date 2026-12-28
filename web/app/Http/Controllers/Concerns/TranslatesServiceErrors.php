<?php

namespace App\Http\Controllers\Concerns;

use Closure;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpException;

/**
 * The shared services report errors in English for the API; portal pages show them in Indonesian.
 */
trait TranslatesServiceErrors
{
    /**
     * @template T
     *
     * @param  Closure(): T  $action
     * @return T
     */
    private function translated(Closure $action): mixed
    {
        try {
            return $action();
        } catch (ValidationException $exception) {
            throw ValidationException::withMessages(array_map(
                fn (array $messages): array => array_map($this->translate(...), $messages),
                $exception->errors(),
            ));
        } catch (HttpException $exception) {
            if ($exception->getStatusCode() !== 409) {
                throw $exception;
            }
            throw ValidationException::withMessages(['form' => $this->translate($exception->getMessage())]);
        }
    }

    private function translate(string $message): string
    {
        return match ($message) {
            'A payslip already exists for this employee and period.' => 'Karyawan ini sudah memiliki slip untuk periode tersebut.',
            'Payroll source data changed. Recalculate and review the draft before publishing.' => 'Data gaji berubah sejak draf dihitung. Simpan ulang draf, periksa nominalnya, lalu terbitkan.',
            'Payslip is not a draft or its version has changed.' => 'Slip sudah diterbitkan atau diubah di tempat lain. Muat ulang halaman.',
            'Future payroll periods are not allowed.' => 'Periode mendatang belum bisa diproses.',
            'A valid company timezone is required for payroll.' => 'Isi zona waktu perusahaan di halaman Organisasi lebih dulu.',
            'An employment end date is required for a resigned or terminated employee.' => 'Isi tanggal berakhir kerja karena karyawan sudah berhenti.',
            'The employment end date cannot precede the join date.' => 'Tanggal berakhir kerja tidak boleh sebelum tanggal bergabung.',
            'The employee has no employment days in this period.' => 'Karyawan tidak bekerja pada periode ini.',
            'Salary history must cover the first employment day in the period.',
            'Salary history is incomplete for the period.' => 'Gaji pokok belum dicatat untuk awal periode ini. Isi di profil karyawan.',
            'Exactly one schedule assignment is required for each employment day.' => 'Karyawan harus memiliki tepat satu jadwal kerja pada setiap hari dalam periode ini.',
            'Confirmed payroll workday history is required for each employment day.',
            'The confirmed workday version is incomplete.' => 'Hari kerja penggajian untuk jadwal karyawan ini belum diatur. Isi di Pengaturan Penggajian.',
            'The period must have at least one scheduled working day.' => 'Periode ini tidak memiliki hari kerja.',
            'Deductions cannot exceed gross pay.' => 'Total potongan melebihi gaji kotor.',
            'The calculated amount exceeds the supported financial range.' => 'Nominal terlalu besar.',
            'The employee needs a payroll profile with tax and BPJS status.' => 'Isi status pajak dan BPJS di profil karyawan lebih dulu.',
            'Income, contributions, and tax for months without a published payslip are required to settle the annual tax.' => 'Isi penghasilan, iuran, dan pajak dari bulan yang belum punya slip terbit untuk menghitung pajak setahun.',
            'This code is already in use for the tenant.' => 'Kode ini sudah dipakai.',
            'A department cannot be its own parent.' => 'Departemen tidak bisa menjadi induk dirinya sendiri.',
            'The selected parent department is unavailable.' => 'Departemen induk tidak tersedia atau nonaktif.',
            'The department hierarchy cannot contain a cycle.' => 'Susunan departemen tidak boleh berputar.',
            'The selected department is unavailable.' => 'Departemen tidak tersedia atau nonaktif.',
            'A location used by an attendance default cannot be changed.' => 'Lokasi ini dipakai sebagai lokasi absensi bawaan, jadi tidak bisa diubah.',
            'A location with current or future attendance assignments cannot change its geofence.' => 'Radius tidak bisa diubah karena lokasi ini sedang ditugaskan sebagai lokasi tambahan.',
            'The location must be active and have a geofence and attendance timezone.',
            'The location must have a valid attendance timezone.' => 'Lokasi harus aktif serta memiliki titik, radius, dan zona waktu.',
            'The schedule must be active in the current tenant.' => 'Jadwal tidak tersedia atau nonaktif.',
            'The schedule must define all seven weekdays.' => 'Jadwal harus mengatur ketujuh hari.',
            'The schedule must use active shifts for all working days.' => 'Semua hari kerja pada jadwal harus memakai shift yang aktif.',
            'The employee must be active.' => 'Hanya karyawan aktif yang dapat menerima lokasi tambahan.',
            'The location must be active and have a valid geofence and timezone.' => 'Lokasi harus aktif serta memiliki titik, radius, dan zona waktu.',
            'The start date must not be in the past at the location.' => 'Tanggal mulai sudah lewat menurut zona waktu lokasi.',
            'The assignment overlaps an existing assignment for this location.' => 'Karyawan sudah memiliki lokasi ini pada rentang tanggal tersebut.',
            'A contract cannot be added to a resigned or terminated employee.' => 'Kontrak tidak bisa ditambahkan untuk karyawan yang sudah berhenti.',
            'A completed or terminated contract cannot be reactivated.' => 'Kontrak yang sudah selesai atau dihentikan tidak bisa diaktifkan lagi.',
            'The contract end date must be on or after its start date.' => 'Tanggal akhir kontrak tidak boleh sebelum tanggal mulai.',
            'The contract dates overlap another contract for this employee.' => 'Tanggal kontrak bertumpang tindih dengan kontrak lain.',
            'This contract number is already in use for the tenant.' => 'Nomor kontrak ini sudah dipakai.',
            'A valid company timezone is required to send announcements.' => 'Isi zona waktu perusahaan di halaman Organisasi lebih dulu.',
            'The start time must be in the future.' => 'Waktu mulai sudah lewat.',
            'The reminder time has already passed.' => 'Waktu pengingat sudah lewat. Pilih pengingat yang lebih dekat ke acara.',
            'The company has no active employees.' => 'Belum ada karyawan aktif.',
            'Every recipient must be an active employee of this company.' => 'Semua penerima harus karyawan aktif. Muat ulang halaman, lalu pilih lagi.',
            'An announcement cannot be cancelled after its start time.' => 'Acara sudah dimulai, jadi pesan tidak bisa dibatalkan.',
            'This announcement was already cancelled.' => 'Pesan ini sudah dibatalkan.',
            default => $message,
        };
    }
}
