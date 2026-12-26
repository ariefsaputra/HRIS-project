<?php

namespace App\Services\Push;

use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/** Sends messages through the Firebase Cloud Messaging HTTP v1 API. */
class FirebaseMessaging
{
    private const TOKEN_URL = 'https://oauth2.googleapis.com/token';

    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    private ?string $accessToken = null;

    private int $accessTokenExpiresAt = 0;

    /** Push stays off until the service account key is placed on the server. */
    public function isConfigured(): bool
    {
        return is_file((string) config('services.firebase.credentials'));
    }

    /**
     * @param  array<string, mixed>  $message
     * @return bool false when the phone no longer accepts messages, so its registration should be removed
     */
    public function send(array $message): bool
    {
        $credentials = $this->credentials();
        $response = Http::withToken($this->accessToken($credentials))
            ->connectTimeout(5)->timeout(10)
            ->post("https://fcm.googleapis.com/v1/projects/{$credentials['project_id']}/messages:send", ['message' => $message]);
        if ($response->successful()) {
            return true;
        }
        $code = $this->errorCode($response);
        if ($code === 'UNREGISTERED' || $code === 'SENDER_ID_MISMATCH') {
            return false;
        }
        if ($response->status() === 401) {
            $this->accessToken = null;
        }
        throw new RuntimeException("Firebase rejected the message ({$response->status()} {$code}).");
    }

    /** @param array{project_id: string, client_email: string, private_key: string} $credentials */
    private function accessToken(array $credentials): string
    {
        $now = time();
        if ($this->accessToken !== null && $now < $this->accessTokenExpiresAt) {
            return $this->accessToken;
        }
        $claims = [
            'iss' => $credentials['client_email'], 'scope' => self::SCOPE, 'aud' => self::TOKEN_URL,
            'iat' => $now, 'exp' => $now + 3600,
        ];
        $unsigned = $this->encode(['alg' => 'RS256', 'typ' => 'JWT']).'.'.$this->encode($claims);
        $key = openssl_pkey_get_private($credentials['private_key']);
        if ($key === false || ! openssl_sign($unsigned, $signature, $key, OPENSSL_ALGO_SHA256)) {
            throw new RuntimeException('The Firebase service account key is invalid.');
        }
        $response = Http::asForm()->connectTimeout(5)->timeout(10)->post(self::TOKEN_URL, [
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $unsigned.'.'.$this->base64Url($signature),
        ]);
        $token = $response->json('access_token');
        if (! $response->successful() || ! is_string($token)) {
            throw new RuntimeException("Google rejected the Firebase service account ({$response->status()}).");
        }
        $this->accessTokenExpiresAt = $now + (int) $response->json('expires_in', 3600) - 60;

        return $this->accessToken = $token;
    }

    /** @return array{project_id: string, client_email: string, private_key: string} */
    private function credentials(): array
    {
        $contents = @file_get_contents((string) config('services.firebase.credentials'));
        $credentials = $contents === false ? null : json_decode($contents, true);
        foreach (['project_id', 'client_email', 'private_key'] as $field) {
            if (! is_array($credentials) || ! is_string($credentials[$field] ?? null) || $credentials[$field] === '') {
                throw new RuntimeException('The Firebase service account file is unreadable or incomplete.');
            }
        }

        return $credentials;
    }

    private function errorCode(Response $response): string
    {
        foreach ((array) $response->json('error.details') as $detail) {
            if (is_string($detail['errorCode'] ?? null)) {
                return $detail['errorCode'];
            }
        }

        return (string) $response->json('error.status', 'UNKNOWN');
    }

    /** @param array<string, int|string> $value */
    private function encode(array $value): string
    {
        return $this->base64Url(json_encode($value, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES));
    }

    private function base64Url(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
