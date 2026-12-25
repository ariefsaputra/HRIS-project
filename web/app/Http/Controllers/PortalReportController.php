<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Services\Attendance\AttendanceSummaryService;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\ReportSummaryService;
use App\Tenancy\TenantContext;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalReportController extends Controller
{
    use RendersPortalPages;

    public function show(Request $request, ReportSummaryService $reports, AttendanceSummaryService $attendance, ScheduleTimeResolver $timeResolver, TenantContext $tenantContext): HttpResponse
    {
        $context = $this->approvalContext($request, rules: ['month' => ['nullable', 'date_format:Y-m']]);
        $tenant = $context['tenant'];
        $month = $context['input']['month'] ?? Carbon::now($this->companyTimezone($tenant, $timeResolver))->format('Y-m');
        $report = null;
        if ($tenant !== null) {
            $tenantContext->set($tenant);
            $from = $month.'-01';
            $to = Carbon::parse($from)->endOfMonth()->toDateString();
            $report = [
                'active_employees' => $reports->activeEmployees($context['user'])['active'],
                'attendance' => $reports->attendance($context['user'], $from, $to),
                'leave' => $reports->leave($context['user'], $from, $to),
                'payslips' => $reports->payslips($context['user'], $month)['published'],
                'recap' => $attendance->forTenant($tenant, ['from' => $from, 'to' => $to, 'search' => $context['search'], 'per_page' => 20]),
            ];
        }

        return $this->renderPage($request, 'Reports', [
            ...$context['props'],
            'month' => $month,
            'report' => $report,
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }
}
