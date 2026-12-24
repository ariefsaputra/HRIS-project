<?php

namespace App\Console\Commands;

use App\Services\Attendance\AttendanceClosureService;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;

class CloseOverdueAttendanceCommand extends Command
{
    protected $signature = 'attendance:close-overdue';

    protected $description = 'Mark open attendance past its clock-out window as missing a clock-out';

    public function handle(AttendanceClosureService $closures): int
    {
        $result = $closures->closeOverdue(Carbon::now('UTC')->toDateTimeImmutable());
        $this->info("Closed: {$result['closed']}; failed: {$result['failed']}.");

        return $result['failed'] > 0 ? self::FAILURE : self::SUCCESS;
    }
}
