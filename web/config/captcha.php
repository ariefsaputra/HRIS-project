<?php

return [

    // The captcha is on only when both keys are set, so registration keeps working before they exist.
    'turnstile' => [
        'site_key' => env('TURNSTILE_SITE_KEY'),
        'secret_key' => env('TURNSTILE_SECRET_KEY'),
    ],

];
