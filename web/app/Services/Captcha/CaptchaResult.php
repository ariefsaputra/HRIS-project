<?php

namespace App\Services\Captcha;

enum CaptchaResult
{
    case Passed;
    case Rejected;
    case Unavailable;
}
