<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AppNotification;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    public function index(Request $request)
    {
        $uid = $request->user()->id;
        $items = AppNotification::where('user_id', $uid)->orderByDesc('id')->limit(50)->get()
            ->map(fn ($n) => [
                'id' => $n->id,
                'title' => $n->title,
                'body' => $n->body,
                'data' => $n->data,
                'read' => $n->read_at !== null,
                'created_at' => $n->created_at?->toIso8601String(),
            ]);

        return [
            'data' => $items,
            'unread' => AppNotification::where('user_id', $uid)->whereNull('read_at')->count(),
        ];
    }

    public function markRead(Request $request)
    {
        $q = AppNotification::where('user_id', $request->user()->id)->whereNull('read_at');
        if ($request->filled('ids')) {
            $q->whereIn('id', (array) $request->input('ids'));
        }
        $q->update(['read_at' => now()]);

        return ['ok' => true];
    }
}
