<?php

namespace App\Console\Commands;

use App\Services\Leave\AnnualLeaveGrantService;
use Illuminate\Console\Command;

class GrantAnnualLeaveCommand extends Command
{
    protected $signature = 'leave-balances:grant';

    protected $description = 'Create missing leave balances for the current year from yearly leave rules';

    public function handle(AnnualLeaveGrantService $grants): int
    {
        $result = $grants->grantDue();
        $this->info("Granted: {$result['granted']}; failed: {$result['failed']}.");

        return $result['failed'] > 0 ? self::FAILURE : self::SUCCESS;
    }
}
