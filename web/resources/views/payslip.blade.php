<!doctype html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <title>Slip Gaji {{ $payslip->period->locale('id')->translatedFormat('F Y') }}</title>
    <style>
        body { font-family: DejaVu Sans, sans-serif; font-size: 12px; }
        table { width: 100%; border-collapse: collapse; }
        td { padding: 5px; border-bottom: 1px solid #ddd; }
        td:last-child { text-align: right; }
    </style>
</head>
<body>
    <h1>{{ $payslip->employee_snapshot['company_name'] }}</h1>
    <h2>Slip Gaji {{ $payslip->period->locale('id')->translatedFormat('F Y') }}</h2>
    <p>{{ $payslip->employee_snapshot['name'] }} ({{ $payslip->employee_snapshot['employee_number'] }})</p>
    <p>Hari kerja dibayar: {{ $payslip->source_snapshot['paid_workdays'] }} dari {{ $payslip->source_snapshot['total_workdays'] }}</p>
    @php($statutory = $payslip->source_snapshot['statutory'] ?? [])
    <table>
        <tr><td>Gaji pokok</td><td>{{ $rupiah($payslip->base_amount) }}</td></tr>
        @foreach ($payslip->allowances as $line)
            <tr><td>{{ $line['name'] }}</td><td>{{ $rupiah($line['amount']) }}</td></tr>
        @endforeach
        @if (($statutory['overtime_amount'] ?? '0.00') !== '0.00')
            <tr><td>Upah lembur</td><td>{{ $rupiah($statutory['overtime_amount']) }}</td></tr>
        @endif
        <tr><td>Gaji kotor</td><td>{{ $rupiah($payslip->gross_amount) }}</td></tr>
        @foreach ($payslip->deductions as $line)
            <tr><td>{{ $line['name'] }}</td><td>{{ $rupiah('-'.$line['amount']) }}</td></tr>
        @endforeach
        @foreach ($statutory['employee_deductions'] ?? [] as $line)
            <tr><td>{{ $line['name'] }}{{ str_starts_with($line['amount'], '-') ? ' (pengembalian)' : '' }}</td><td>{{ $rupiah(str_starts_with($line['amount'], '-') ? ltrim($line['amount'], '-') : '-'.$line['amount']) }}</td></tr>
        @endforeach
        <tr><td>Total potongan</td><td>{{ $rupiah($payslip->deduction_amount) }}</td></tr>
        <tr><td>Gaji bersih</td><td>{{ $rupiah($payslip->net_amount) }}</td></tr>
    </table>
    @if (($statutory['employer_contributions'] ?? []) !== [])
        <h3>Dibayar perusahaan</h3>
        <table>
            @foreach ($statutory['employer_contributions'] as $line)
                <tr><td>{{ $line['name'] }}</td><td>{{ $rupiah($line['amount']) }}</td></tr>
            @endforeach
        </table>
    @endif
</body>
</html>
