<?php

namespace App\Http\Controllers;

use App\Http\Requests\Api\V1\CsvEmployeeImportRequest;
use App\Services\HrCore\EmployeeImportService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Response;
use Illuminate\Validation\ValidationException;

class PortalEmployeeImportController extends Controller
{
    private const MAX_REPORTED_LINES = 20;

    public function __construct(private readonly EmployeeImportService $service) {}

    public function template(): Response
    {
        return response($this->service->template(), 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="template-karyawan.csv"',
            'Cache-Control' => 'private, no-store',
        ]);
    }

    public function store(CsvEmployeeImportRequest $request, string $tenant): RedirectResponse
    {
        $result = $this->service->import($request->file('file'), (string) $request->user()->getAuthIdentifier());
        if ($result['errors'] !== []) {
            throw ValidationException::withMessages($this->report($result['errors']));
        }

        return redirect()->route('portal.employees', ['tenant' => $tenant]);
    }

    /**
     * @param  array<int|string, array<int, string>>  $errors
     * @return array<string, string>
     */
    private function report(array $errors): array
    {
        ksort($errors);
        $report = [];
        foreach (array_slice($errors, 0, self::MAX_REPORTED_LINES, true) as $line => $messages) {
            $report["line_{$line}"] = "Baris {$line}: ".implode(' ', array_unique(array_map($this->translate(...), $messages)));
        }
        if (count($errors) > self::MAX_REPORTED_LINES) {
            $report['more'] = 'Masih ada '.(count($errors) - self::MAX_REPORTED_LINES).' baris lain yang bermasalah.';
        }

        return $report;
    }

    private function translate(string $message): string
    {
        $known = match ($message) {
            'The CSV file is empty.' => 'Berkas CSV kosong.',
            'The CSV header is invalid or contains unsupported columns.' => 'Judul kolom tidak sesuai template.',
            'The CSV may contain no more than 500 data rows.' => 'Maksimal 500 karyawan per berkas.',
            'The number of fields does not match the CSV header.' => 'Jumlah kolom tidak sama dengan judul kolom.',
            'The employee number is duplicated in this file.' => 'Nomor karyawan muncul lebih dari sekali.',
            'The email is duplicated in this file.' => 'Email muncul lebih dari sekali.',
            'The employee number is already in use for this tenant.' => 'Nomor karyawan sudah dipakai.',
            'The department code does not exist or is inactive.' => 'Kode departemen tidak ditemukan atau nonaktif.',
            'The position code does not exist or is inactive.' => 'Kode jabatan tidak ditemukan atau nonaktif.',
            'The work location code does not exist or is inactive.' => 'Kode lokasi kerja tidak ditemukan atau nonaktif.',
            'The position does not belong to the selected department.' => 'Jabatan tidak berada di departemen tersebut.',
            'An employee cannot report to themselves.' => 'Karyawan tidak bisa menjadi atasannya sendiri.',
            'The manager must have joined by the employee start date.' => 'Atasan harus sudah bergabung pada tanggal karyawan mulai bekerja.',
            'The manager employee number does not exist or is inactive.' => 'Nomor karyawan atasan tidak ditemukan atau nonaktif.',
            'The reporting hierarchy cannot contain a cycle.' => 'Susunan atasan tidak boleh berputar.',
            default => null,
        };
        if ($known !== null) {
            return $known;
        }
        if (preg_match('/^The (?:selected )?([a-z ]+?)(?: field)? (?:is|must|has) /', $message, $field) !== 1) {
            return $message;
        }
        $column = str_replace(' ', '_', $field[1]);

        return str_contains($message, 'is required') ? "Kolom {$column} wajib diisi." : "Isi kolom {$column} tidak valid.";
    }
}
