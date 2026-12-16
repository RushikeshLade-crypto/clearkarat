<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function login(Request $request)
    {
        $data = $request->validate([
            'phone' => 'required|string',
            'password' => 'required|string',
            'device_name' => 'nullable|string|max:60',
        ]);
        $user = User::where('phone', preg_replace('/\D/', '', $data['phone']))->first();
        if (!$user || !Hash::check($data['password'], $user->password)) {
            throw ValidationException::withMessages(['phone' => 'Phone number or password is incorrect.']);
        }

        return [
            'token' => $user->createToken($data['device_name'] ?? 'app')->plainTextToken,
            'user' => $this->me($user),
        ];
    }

    public function register(Request $request)
    {
        $data = $request->validate([
            'name' => 'required|string|max:80',
            'name_local' => 'nullable|string|max:80',
            'phone' => 'required|string|max:20',
            'password' => 'required|string|min:6',
            'role' => ['required', Rule::in([User::JEWELLER, User::KARIGAR])],
            'business_name' => 'nullable|string|max:120',
            'city' => 'nullable|string|max:60',
            'language' => ['nullable', Rule::in(['en', 'hi', 'mr'])],
        ]);
        $data['phone'] = preg_replace('/\D/', '', $data['phone']);
        if (User::where('phone', $data['phone'])->exists()) {
            throw ValidationException::withMessages(['phone' => 'This phone number is already registered.']);
        }
        $user = User::create($data + ['language' => 'en']);

        return response()->json([
            'token' => $user->createToken('app')->plainTextToken,
            'user' => $this->me($user),
        ], 201);
    }

    public function show(Request $request)
    {
        return ['user' => $this->me($request->user())];
    }

    public function update(Request $request)
    {
        $data = $request->validate([
            'name_local' => 'nullable|string|max:80',
            'city' => 'nullable|string|max:60',
            'language' => ['nullable', Rule::in(['en', 'hi', 'mr'])],
            'profile_public' => 'nullable|boolean',
            'fcm_token' => 'nullable|string|max:400',
        ]);
        $request->user()->fill(array_filter($data, fn ($v) => $v !== null))->save();

        return ['user' => $this->me($request->user()->fresh())];
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()?->delete();

        return ['ok' => true];
    }

    private function me(User $user): array
    {
        return $user->summary() + [
            'language' => $user->language,
            'profile_public' => $user->profile_public,
        ];
    }
}
