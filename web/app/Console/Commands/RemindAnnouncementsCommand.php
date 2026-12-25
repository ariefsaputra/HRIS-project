<?php

namespace App\Console\Commands;

use App\Services\AnnouncementService;
use Illuminate\Console\Command;

class RemindAnnouncementsCommand extends Command
{
    protected $signature = 'announcements:remind';

    protected $description = 'Notify recipients of announcements whose reminder time has arrived';

    public function handle(AnnouncementService $announcements): int
    {
        $result = $announcements->remindDue();
        $this->info("Sent: {$result['sent']}; failed: {$result['failed']}.");

        return $result['failed'] > 0 ? self::FAILURE : self::SUCCESS;
    }
}
