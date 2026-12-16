<?php

namespace App\Services;

use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Stores an in-app notification in the recipient's language and, when Firebase is configured
 * (FCM_CREDENTIALS=path/to/service-account.json), also sends a push via FCM HTTP v1.
 * Push failures are logged and never block the ledger.
 */
class NotificationService
{
    private const TEXT = [
        'tx_pending' => [
            'en' => ['Approval needed', ':who recorded a gold :type of :weight g (:code). Please check and approve.'],
            'hi' => ['मंज़ूरी चाहिए', ':who ने :weight ग्राम सोने का :type दर्ज किया (:code)। कृपया जाँचकर मंज़ूर करें।'],
            'mr' => ['मंजुरी हवी', ':who यांनी :weight ग्रॅम सोन्याचा :type नोंदवला (:code). कृपया तपासून मंजूर करा.'],
        ],
        'tx_approved' => [
            'en' => ['Entry approved', ':code approved by :who. Ledger updated.'],
            'hi' => ['एंट्री मंज़ूर', ':code को :who ने मंज़ूर किया। खाता अपडेट हुआ।'],
            'mr' => ['नोंद मंजूर', ':code ला :who यांनी मंजुरी दिली. खाते अद्ययावत झाले.'],
        ],
        'tx_rejected' => [
            'en' => ['Entry rejected', ':who rejected :code: :reason'],
            'hi' => ['एंट्री अस्वीकार', ':who ने :code अस्वीकार किया: :reason'],
            'mr' => ['नोंद नाकारली', ':who यांनी :code नाकारली: :reason'],
        ],
        'amendment_requested' => [
            'en' => ['Correction requested', ':who wants to correct :code: :reason'],
            'hi' => ['सुधार का अनुरोध', ':who :code में सुधार चाहते हैं: :reason'],
            'mr' => ['दुरुस्तीची विनंती', ':who यांना :code मध्ये दुरुस्ती हवी आहे: :reason'],
        ],
        'amendment_approved' => [
            'en' => ['Correction approved', 'Correction to :code was approved by :who. Ledger updated.'],
            'hi' => ['सुधार मंज़ूर', ':code का सुधार :who ने मंज़ूर किया। खाता अपडेट हुआ।'],
            'mr' => ['दुरुस्ती मंजूर', ':code ची दुरुस्ती :who यांनी मंजूर केली. खाते अद्ययावत झाले.'],
        ],
        'amendment_rejected' => [
            'en' => ['Correction declined', ':who declined the correction to :code: :reason'],
            'hi' => ['सुधार अस्वीकार', ':who ने :code का सुधार अस्वीकार किया: :reason'],
            'mr' => ['दुरुस्ती नाकारली', ':who यांनी :code ची दुरुस्ती नाकारली: :reason'],
        ],
    ];

    private const TYPE_WORD = [
        'en' => ['issue' => 'issue', 'return' => 'return'],
        'hi' => ['issue' => 'जारी', 'return' => 'वापसी'],
        'mr' => ['issue' => 'दिलेला माल', 'return' => 'परतावा'],
    ];

    public function notify(int $userId, string $key, array $params = [], array $data = []): void
    {
        $user = User::find($userId);
        if (!$user) {
            return;
        }
        $lang = in_array($user->language, ['en', 'hi', 'mr'], true) ? $user->language : 'en';
        if (isset($params['type'])) {
            $params['type'] = self::TYPE_WORD[$lang][$params['type']] ?? $params['type'];
        }
        [$title, $body] = self::TEXT[$key][$lang] ?? self::TEXT[$key]['en'];
        foreach ($params as $k => $v) {
            $body = str_replace(':' . $k, (string) $v, $body);
        }

        AppNotification::create([
            'user_id' => $user->id,
            'title' => $title,
            'body' => mb_substr($body, 0, 250),
            'data' => ['kind' => $key] + $data,
        ]);

        if ($user->fcm_token && config('services.fcm.credentials')) {
            $token = $user->fcm_token;
            dispatch(fn () => $this->push($token, $title, $body, ['kind' => $key] + $data))->afterResponse();
        }
    }

    public function push(string $deviceToken, string $title, string $body, array $data): void
    {
        try {
            $creds = json_decode((string) file_get_contents(config('services.fcm.credentials')), true, 512, JSON_THROW_ON_ERROR);
            $access = Cache::remember('fcm_access_token', 3000, fn () => $this->accessToken($creds));
            Http::withToken($access)->post(
                "https://fcm.googleapis.com/v1/projects/{$creds['project_id']}/messages:send",
                ['message' => [
                    'token' => $deviceToken,
                    'notification' => ['title' => $title, 'body' => $body],
                    'data' => array_map('strval', $data),
                ]]
            )->throw();
        } catch (\Throwable $e) {
            Log::warning('FCM push failed: ' . $e->getMessage());
        }
    }

    private function accessToken(array $creds): string
    {
        $b64 = fn (string $s) => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
        $now = time();
        $unsigned = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])) . '.' . $b64(json_encode([
            'iss' => $creds['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud' => 'https://oauth2.googleapis.com/token',
            'iat' => $now,
            'exp' => $now + 3600,
        ]));
        openssl_sign($unsigned, $signature, $creds['private_key'], OPENSSL_ALGO_SHA256);

        return Http::asForm()->post('https://oauth2.googleapis.com/token', [
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $unsigned . '.' . $b64($signature),
        ])->throw()->json('access_token');
    }
}
