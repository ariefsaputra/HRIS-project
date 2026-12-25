<?php

namespace App\Services\Payroll;

use App\Models\CompanyHoliday;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeePayrollProfile;
use App\Models\OvertimeRequest;
use App\Models\Payslip;
use App\Models\StatutoryPayrollSetting;
use Brick\Math\BigDecimal;
use Brick\Math\RoundingMode;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;

/**
 * Overtime pay (PP 35/2021), BPJS contributions, and employee income tax
 * (PPh 21, PP 58/2023) for one monthly payslip.
 */
class StatutoryPayrollService
{
    /**
     * Returns null when the company has not turned statutory payroll on for the month.
     *
     * @param  array{first: Carbon, last: Carbon, final_month: bool, salary: string, base: BigDecimal, daily: list<array<string, mixed>>, working_days_per_week: array<string, int>}  $employment
     * @param  list<array{name: string, amount: string, is_fixed?: bool}>  $allowances
     * @param  array{gross: string, pension: string, tax: string}|null  $opening
     * @return array<string, mixed>|null
     */
    public function calculate(Employee $employee, Carbon $month, array $employment, array $allowances, ?array $opening): ?array
    {
        $setting = StatutoryPayrollSetting::query()->where('tenant_id', $employee->tenant_id)
            ->whereDate('effective_date', '<=', $month->toDateString())
            ->orderByDesc('effective_date')->orderByDesc('revision')->first();
        if ($setting === null || ! ($setting->overtime_enabled || $setting->bpjs_enabled || $setting->income_tax_enabled)) {
            return null;
        }

        $fixedWage = BigDecimal::of($employment['salary']);
        $gross = $employment['base'];
        foreach ($allowances as $line) {
            $gross = $gross->plus($line['amount']);
            if ($line['is_fixed'] ?? false) {
                $fixedWage = $fixedWage->plus($line['amount']);
            }
        }

        $result = [
            'setting_id' => $setting->id, 'fixed_wage' => (string) $fixedWage->toScale(2),
            'overtime' => [], 'overtime_amount' => '0.00',
            'employee_deductions' => [], 'employer_contributions' => [], 'tax' => null,
        ];
        if ($setting->overtime_enabled) {
            [$result['overtime'], $overtime] = $this->overtime($employee, $employment, $fixedWage);
            $result['overtime_amount'] = (string) $overtime->toScale(2);
            $gross = $gross->plus($overtime);
        }
        if (! $setting->bpjs_enabled && ! $setting->income_tax_enabled) {
            return $result;
        }

        $profile = EmployeePayrollProfile::query()->where('tenant_id', $employee->tenant_id)
            ->where('employee_id', $employee->id)->first();
        if ($profile === null) {
            throw ValidationException::withMessages(['employee_id' => 'The employee needs a payroll profile with tax and BPJS status.']);
        }
        $result['profile'] = $profile->only(['ptkp_status', 'bpjs_employment', 'bpjs_pension', 'bpjs_health']);
        $taxable = $gross;
        $pension = BigDecimal::zero();
        if ($setting->bpjs_enabled) {
            $bpjs = $this->bpjs($setting, $profile, $fixedWage);
            $result['employee_deductions'] = $bpjs['employee'];
            $result['employer_contributions'] = $bpjs['employer'];
            // Accident, death, and health premiums paid by the employer are employee income;
            // old-age and pension contributions are not taxed until they are paid out.
            foreach ($bpjs['employer'] as $line) {
                if (in_array($line['code'], ['jkk', 'jkm', 'health'], true)) {
                    $taxable = $taxable->plus($line['amount']);
                }
            }
            foreach ($bpjs['employee'] as $line) {
                if (in_array($line['code'], ['jht', 'jp'], true)) {
                    $pension = $pension->plus($line['amount']);
                }
            }
        }
        if ($setting->income_tax_enabled) {
            $result['tax'] = $this->incomeTax($employee, $month, $employment['final_month'], $profile->ptkp_status, $taxable, $pension, $opening);
            if (! BigDecimal::of($result['tax']['amount'])->isZero()) {
                $result['employee_deductions'][] = ['code' => 'pph21', 'name' => 'PPh 21', 'amount' => $result['tax']['amount']];
            }
        }

        return $result;
    }

    /**
     * @param  array<string, mixed>  $employment
     * @return array{list<array<string, mixed>>, BigDecimal}
     */
    private function overtime(Employee $employee, array $employment, BigDecimal $wage): array
    {
        $timezone = CompanyProfile::query()->where('tenant_id', $employee->tenant_id)->value('timezone');
        $from = Carbon::parse($employment['first']->toDateString(), $timezone);
        $until = Carbon::parse($employment['last']->toDateString(), $timezone)->addDay();
        $requests = OvertimeRequest::query()->where('tenant_id', $employee->tenant_id)->where('employee_id', $employee->id)
            ->where('status', 'approved')->where('planned_start_at', '>=', $from->copy()->utc())
            ->where('planned_start_at', '<', $until->copy()->utc())->orderBy('planned_start_at')->orderBy('id')->get();
        $holidays = CompanyHoliday::query()->where('tenant_id', $employee->tenant_id)
            ->whereDate('date', '>=', $employment['first']->toDateString())
            ->whereDate('date', '<=', $employment['last']->toDateString())
            ->get()->mapWithKeys(fn (CompanyHoliday $holiday): array => [$holiday->date->toDateString() => true]);
        $days = collect($employment['daily'])->keyBy('date');
        $total = BigDecimal::zero();
        $lines = [];
        $byDate = $requests->groupBy(fn (OvertimeRequest $request): string => $request->planned_start_at->setTimezone($timezone)->toDateString());
        foreach ($byDate as $date => $items) {
            $minutes = (int) $items->sum(fn (OvertimeRequest $request): int => (int) $request->planned_start_at->diffInMinutes($request->planned_end_at));
            $day = $days[$date];
            $restDay = ! $day['working'] || $holidays->has($date);
            $weightedMinutes = $this->weightedMinutes($minutes, $restDay, $employment['working_days_per_week'][$day['workday_version_id']]);
            $amount = $wage->multipliedBy($weightedMinutes)->dividedBy(173 * 60, 0, RoundingMode::HalfUp);
            $total = $total->plus($amount);
            $lines[] = [
                'date' => $date, 'minutes' => $minutes, 'rest_day' => $restDay,
                'multiplied_hours' => (string) BigDecimal::of($weightedMinutes)->dividedBy(60, 2, RoundingMode::HalfUp),
                'amount' => (string) $amount->toScale(2), 'request_ids' => $items->pluck('id')->all(),
            ];
        }

        return [$lines, $total];
    }

    /** Minutes multiplied by the PP 35/2021 article 31 factors. */
    private function weightedMinutes(int $minutes, bool $restDay, int $workingDaysPerWeek): string
    {
        $doubleHours = $workingDaysPerWeek >= 6 ? 7 : 8;
        $tiers = $restDay ? [[$doubleHours * 60, '2'], [60, '3'], [null, '4']] : [[60, '1.5'], [null, '2']];
        $total = BigDecimal::zero();
        foreach ($tiers as [$length, $factor]) {
            $part = $length === null ? $minutes : min($minutes, $length);
            $total = $total->plus(BigDecimal::of($factor)->multipliedBy($part));
            $minutes -= $part;
        }

        return (string) $total;
    }

    /** @return array{employee: list<array{code: string, name: string, amount: string}>, employer: list<array{code: string, name: string, amount: string}>} */
    private function bpjs(StatutoryPayrollSetting $setting, EmployeePayrollProfile $profile, BigDecimal $wage): array
    {
        /** @var array<string, string> $rates */
        $rates = config('statutory_payroll.bpjs');
        $employee = [];
        $employer = [];
        $line = fn (string $code, string $name, BigDecimal $base, string $rate): array => [
            'code' => $code, 'name' => $name,
            'amount' => (string) $base->multipliedBy($rate)->dividedBy(100, 0, RoundingMode::HalfUp)->toScale(2),
        ];
        if ($profile->bpjs_employment) {
            $employee[] = $line('jht', 'BPJS JHT', $wage, $rates['jht_employee']);
            $employer[] = $line('jht', 'BPJS JHT', $wage, $rates['jht_employer']);
            $employer[] = $line('jkk', 'BPJS JKK', $wage, $setting->jkk_rate);
            $employer[] = $line('jkm', 'BPJS JKM', $wage, $rates['jkm_employer']);
        }
        if ($profile->bpjs_pension) {
            $base = BigDecimal::min($wage, $setting->pension_wage_cap);
            $employee[] = $line('jp', 'BPJS JP', $base, $rates['jp_employee']);
            $employer[] = $line('jp', 'BPJS JP', $base, $rates['jp_employer']);
        }
        if ($profile->bpjs_health) {
            $base = BigDecimal::min(BigDecimal::max($wage, $setting->health_wage_floor ?? '0'), $setting->health_wage_cap);
            $employee[] = $line('health', 'BPJS Kesehatan', $base, $rates['health_employee']);
            $employer[] = $line('health', 'BPJS Kesehatan', $base, $rates['health_employer']);
        }

        return ['employee' => $employee, 'employer' => $employer];
    }

    /**
     * Uses the monthly effective rate, except in December or the last month of
     * employment, when the tax for the whole year is settled.
     *
     * @param  array{gross: string, pension: string, tax: string}|null  $opening
     * @return array<string, mixed>
     */
    private function incomeTax(Employee $employee, Carbon $month, bool $finalMonth, string $ptkpStatus, BigDecimal $gross, BigDecimal $pension, ?array $opening): array
    {
        $ptkp = config("statutory_payroll.ptkp.{$ptkpStatus}");
        $tax = [
            'method' => 'monthly', 'gross' => (string) $gross->toScale(2), 'pension' => (string) $pension->toScale(2),
            'ptkp_status' => $ptkpStatus, 'opening' => null,
        ];
        if (! $finalMonth) {
            $rate = collect(config("statutory_payroll.monthly_tax.{$ptkp['category']}"))
                ->first(fn (array $tier): bool => $tier[0] === null || $gross->isLessThanOrEqualTo($tier[0]))[1];

            return [...$tax, 'category' => $ptkp['category'], 'rate' => $rate, 'amount' => (string) $this->percent($gross, $rate)->toScale(2)];
        }

        $yearStart = $month->copy()->startOfYear();
        $firstMonth = $employee->join_date->greaterThan($yearStart) ? $employee->join_date->copy()->startOfMonth() : $yearStart;
        $earlier = Payslip::query()->where('tenant_id', $employee->tenant_id)->where('employee_id', $employee->id)
            ->where('status', 'published')->whereDate('period', '>=', $firstMonth->toDateString())
            ->whereDate('period', '<', $month->toDateString())->get()
            ->map(fn (Payslip $payslip): ?array => $payslip->source_snapshot['statutory']['tax'] ?? null)->filter();
        $previousMonths = $month->month - $firstMonth->month;
        if ($earlier->count() < $previousMonths && $opening === null) {
            throw ValidationException::withMessages(['tax_opening' => 'Income, contributions, and tax for months without a published payslip are required to settle the annual tax.']);
        }
        $annualGross = $gross->plus($opening['gross'] ?? '0');
        $annualPension = $pension->plus($opening['pension'] ?? '0');
        $withheld = BigDecimal::of($opening['tax'] ?? '0');
        foreach ($earlier as $item) {
            $annualGross = $annualGross->plus($item['gross']);
            $annualPension = $annualPension->plus($item['pension']);
            $withheld = $withheld->plus($item['amount']);
        }
        $cost = config('statutory_payroll.occupational_cost');
        $occupational = BigDecimal::min($this->percent($annualGross, $cost['percent']), $cost['monthly_cap'] * ($previousMonths + 1));
        $taxable = $annualGross->minus($occupational)->minus($annualPension)->minus($ptkp['amount']);
        $taxable = $taxable->isNegative() ? BigDecimal::zero()
            : $taxable->dividedBy(1000, 0, RoundingMode::Down)->multipliedBy(1000);
        $annualTax = BigDecimal::zero();
        $lower = BigDecimal::zero();
        foreach (config('statutory_payroll.annual_tax') as [$upper, $rate]) {
            $top = $upper === null ? $taxable : BigDecimal::min($taxable, $upper);
            if ($top->isLessThanOrEqualTo($lower)) {
                break;
            }
            $annualTax = $annualTax->plus($this->percent($top->minus($lower), $rate));
            $lower = $top;
        }

        return [
            ...$tax, 'method' => 'annual', 'opening' => $opening,
            'annual_gross' => (string) $annualGross->toScale(2), 'occupational_cost' => (string) $occupational->toScale(2),
            'annual_pension' => (string) $annualPension->toScale(2), 'ptkp' => $ptkp['amount'],
            'taxable_income' => (string) $taxable->toScale(2), 'annual_tax' => (string) $annualTax->toScale(2),
            'already_withheld' => (string) $withheld->toScale(2),
            // Negative when too much was withheld; the difference is paid back to the employee.
            'amount' => (string) $annualTax->minus($withheld)->toScale(2),
        ];
    }

    private function percent(BigDecimal $amount, string $rate): BigDecimal
    {
        return $amount->multipliedBy($rate)->dividedBy(100, 0, RoundingMode::Down);
    }
}
