<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\UserPreference;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MobilePreferenceController extends Controller
{
    private const DEFAULT_LEGAL = [
        'terms_accepted' => false,
        'terms_version' => '1.0',
        'terms_accepted_at' => null,
        'privacy_version' => '1.0',
        'consent_video_and_imu' => false,
        'consent_audio_narration' => false,
        'consent_ai_dataset' => false,
    ];

    private const DEFAULT_NOTIFICATIONS = [
        'push_task_and_qc' => true,
        'push_capture_and_imu' => true,
        'push_system_and_upload' => true,
        'email_summary_and_payout' => true,
        'email_product_updates' => true,
        'email_community_news' => false,
        'sms_urgent_alerts' => false,
    ];

    public function showLanguage(Request $request): JsonResponse
    {
        $language = $this->preferenceFor($request->user())->language;

        return response()->json([
            'language' => $language,
            'data' => ['language' => $language],
        ]);
    }

    public function updateLanguage(Request $request): JsonResponse
    {
        $data = $request->validate([
            'language' => ['required', 'string', 'max:16', 'regex:/\A[a-z]{2}(?:-[a-z]{2})?\z/i'],
        ]);

        $language = strtolower($data['language']);
        $preference = $this->preferenceFor($request->user());
        $preference->update(['language' => $language]);

        return response()->json([
            'language' => $language,
            'data' => ['language' => $language],
        ]);
    }

    public function showLegal(Request $request): JsonResponse
    {
        $legal = $this->merged($this->preferenceFor($request->user())->legal, self::DEFAULT_LEGAL);

        return response()->json($legal + ['data' => $legal]);
    }

    public function updateLegal(Request $request): JsonResponse
    {
        $data = $request->validate([
            'terms_accepted' => 'sometimes|boolean',
            'terms_version' => 'sometimes|string|max:24',
            'terms_accepted_at' => 'sometimes|nullable|date',
            'privacy_version' => 'sometimes|string|max:24',
            'consent_video_and_imu' => 'sometimes|boolean',
            'consent_audio_narration' => 'sometimes|boolean',
            'consent_ai_dataset' => 'sometimes|boolean',
        ]);

        $preference = $this->preferenceFor($request->user());
        $legal = $this->merged($data, $this->merged($preference->legal, self::DEFAULT_LEGAL));
        $preference->update(['legal' => $legal]);

        return response()->json($legal + ['data' => $legal]);
    }

    public function showNotifications(Request $request): JsonResponse
    {
        $notifications = $this->merged(
            $this->preferenceFor($request->user())->notifications,
            self::DEFAULT_NOTIFICATIONS
        );

        return response()->json($notifications + ['data' => $notifications]);
    }

    public function updateNotifications(Request $request): JsonResponse
    {
        $data = $request->validate([
            'push_task_and_qc' => 'sometimes|boolean',
            'push_capture_and_imu' => 'sometimes|boolean',
            'push_system_and_upload' => 'sometimes|boolean',
            'email_summary_and_payout' => 'sometimes|boolean',
            'email_product_updates' => 'sometimes|boolean',
            'email_community_news' => 'sometimes|boolean',
            'sms_urgent_alerts' => 'sometimes|boolean',
        ]);

        $preference = $this->preferenceFor($request->user());
        $notifications = $this->merged($data, $this->merged($preference->notifications, self::DEFAULT_NOTIFICATIONS));
        $preference->update(['notifications' => $notifications]);

        return response()->json($notifications + ['data' => $notifications]);
    }

    private function preferenceFor(User $user): UserPreference
    {
        return UserPreference::firstOrCreate(
            ['user_id' => $user->id],
            [
                'language' => 'id',
                'legal' => self::DEFAULT_LEGAL,
                'notifications' => self::DEFAULT_NOTIFICATIONS,
            ]
        );
    }

    private function merged(?array $values, array $defaults): array
    {
        return array_replace($defaults, array_intersect_key($values ?? [], $defaults));
    }
}
