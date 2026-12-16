<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<User> */
class UserFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'phone' => '9' . fake()->unique()->numerify('#########'),
            'role' => User::KARIGAR,
            'language' => 'en',
            'password' => 'password',
            'remember_token' => Str::random(10),
        ];
    }

    public function jeweller(): static
    {
        return $this->state(fn () => ['role' => User::JEWELLER, 'business_name' => fake()->company() . ' Jewellers']);
    }

    public function karigar(): static
    {
        return $this->state(fn () => ['role' => User::KARIGAR]);
    }
}
