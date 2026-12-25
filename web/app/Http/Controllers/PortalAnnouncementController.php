<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Http\Controllers\Concerns\TranslatesServiceErrors;
use App\Http\Requests\Api\V1\AnnouncementRequest;
use App\Models\Announcement;
use App\Models\AnnouncementRecipient;
use App\Models\Employee;
use App\Models\Tenant;
use App\Models\User;
use App\Services\AnnouncementService;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\OperationalNotificationService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalAnnouncementController extends Controller
{
    use RendersPortalPages, TranslatesServiceErrors;

    public function __construct(
        private readonly AnnouncementService $announcements,
        private readonly OperationalNotificationService $notifications,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request, ScheduleTimeResolver $timeResolver): HttpResponse
    {
        $context = $this->approvalContext($request, rules: ['type' => ['nullable', 'in:'.implode(',', Announcement::TYPES)]]);
        $tenant = $context['tenant'];
        $type = $context['input']['type'] ?? null;

        return $this->renderPage($request, 'Announcements', [
            ...$context['props'],
            'type' => $type ?? '',
            'timezone' => $this->companyTimezone($tenant, $timeResolver),
            'reminderMinutes' => Announcement::REMINDER_MINUTES,
            'storeUrl' => $tenant === null ? null : route('portal.announcements.store', $tenant->id),
            'employees' => $tenant === null ? [] : $this->activeEmployees($tenant),
            'announcements' => $tenant === null ? null : $this->announcements
                ->list($tenant, ['type' => $type, 'search' => $context['search']], 15)
                ->through(fn (Announcement $item): array => $this->row($tenant, $item)),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function show(Request $request, string $tenant, string $announcement): HttpResponse
    {
        $company = $this->tenantContext->current();
        $item = $this->announcements->find($company, $announcement);
        $recipients = $this->announcements->recipients($item, 50);
        $reachable = $this->notifications->reachableEmployees($company, $recipients->pluck('employee_id')->all());

        return $this->renderPage($request, 'Announcement', [
            'companyName' => $company->name,
            'backUrl' => route('portal.announcements', ['tenant' => $company->id]),
            'announcement' => [
                ...$this->row($company, $item),
                'body' => $item->body,
                'timezone' => $item->timezone,
                'remind_at' => $item->remind_at?->toIso8601String(),
                'reminded_at' => $item->reminded_at?->toIso8601String(),
                'cancel_url' => $item->cancelled_at === null && ! $item->hasStarted()
                    ? route('portal.announcements.cancel', [$company->id, $item->id]) : null,
            ],
            'recipients' => $recipients->through(fn (AnnouncementRecipient $recipient): array => [
                'id' => $recipient->id,
                ...$this->employeeIdentity($recipient->employee),
                'read_at' => $recipient->read_at?->toIso8601String(),
                'has_account' => $reachable->has($recipient->employee_id),
            ]),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function store(AnnouncementRequest $request, string $tenant): RedirectResponse
    {
        $this->translated(fn () => $this->announcements->send(
            $this->tenantContext->current(), $this->actor($request), $request->validated(),
        ));

        return redirect()->route('portal.announcements', ['tenant' => $tenant]);
    }

    public function cancel(Request $request, string $tenant, string $announcement): RedirectResponse
    {
        $this->translated(fn () => $this->announcements->cancel(
            $this->tenantContext->current(), $this->actor($request), $announcement,
        ));

        return back();
    }

    /** @return array<string, mixed> */
    private function row(Tenant $tenant, Announcement $item): array
    {
        return [
            'id' => $item->id,
            'type' => $item->type,
            'title' => $item->title,
            'location' => $item->location,
            'audience' => $item->audience,
            'starts_at' => $item->starts_at?->toIso8601String(),
            'ends_at' => $item->ends_at?->toIso8601String(),
            'sender_name' => $item->createdBy?->name,
            'recipient_count' => $item->recipients_count,
            'read_count' => $item->read_count,
            'cancelled' => $item->cancelled_at !== null,
            'created_at' => $item->created_at->toIso8601String(),
            'show_url' => route('portal.announcements.show', [$tenant->id, $item->id]),
        ];
    }

    /** @return list<array<string, mixed>> */
    private function activeEmployees(Tenant $tenant): array
    {
        $employees = Employee::query()->where('tenant_id', $tenant->id)->where('status', 'active')
            ->orderBy('first_name')->orderBy('employee_number')->get();
        $reachable = $this->notifications->reachableEmployees($tenant);

        return $employees->map(fn (Employee $employee): array => [
            'id' => $employee->id,
            ...$this->employeeIdentity($employee),
            'has_account' => $reachable->has($employee->id),
        ])->values()->all();
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);

        return $actor;
    }
}
