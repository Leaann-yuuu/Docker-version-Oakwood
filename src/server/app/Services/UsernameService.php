<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class UsernameService
{
    public const MIN_LENGTH = 3;

    public const MAX_LENGTH = 50;

    public const REGEX = '/^[a-z0-9]+([._-][a-z0-9]+)*$/';

    public const REGEX_MESSAGE = 'Username may only contain lowercase letters, numbers, dots, underscores, or hyphens (no spaces or consecutive punctuation).';

    /**
     * Trim and lowercase an optional user-supplied username.
     * Returns null when empty so callers fall back to auto-generation.
     */
    public function normalize(?string $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $trimmed = strtolower(trim($value));

        return $trimmed === '' ? null : $trimmed;
    }

    /**
     * Transliterate accented characters and strip everything outside [a-z0-9].
     */
    public function sanitizeSegment(?string $value): string
    {
        if ($value === null) {
            return '';
        }

        $ascii = Str::ascii($value);

        return strtolower((string) preg_replace('/[^a-zA-Z0-9]/', '', $ascii));
    }

    /**
     * Build the deterministic human-friendly base username (firstname.lastname).
     */
    public function baseCandidate(string $firstName, string $lastName): string
    {
        $first = $this->sanitizeSegment($firstName);
        $last = $this->sanitizeSegment($lastName);

        $base = match (true) {
            $first !== '' && $last !== '' => Str::substr($first, 0, 20).'.'.Str::substr($last, 0, 20),
            $first !== '' => Str::substr($first, 0, 42),
            $last !== '' => Str::substr($last, 0, 42),
            default => 'oakwood.user',
        };

        if (strlen($base) < self::MIN_LENGTH) {
            $base = str_pad($base, self::MIN_LENGTH, '0');
        }

        return $base;
    }

    /**
     * Generate a memorable, unique username without random characters:
     * 1. firstname.lastname
     * 2. firstname.m.lastname (when middle name is provided)
     * 3. firstname.lastname2, firstname.lastname3, ...
     */
    public function generate(string $firstName, string $lastName, ?string $middleName = null): string
    {
        $first = $this->sanitizeSegment($firstName);
        $last = $this->sanitizeSegment($lastName);
        $base = $this->baseCandidate($firstName, $lastName);

        if (! $this->exists($base)) {
            return $base;
        }

        $middle = $this->sanitizeSegment($middleName);
        if ($middle !== '' && $first !== '' && $last !== '') {
            $withMiddle = Str::substr($first, 0, 19).'.'.$middle[0].'.'.Str::substr($last, 0, 19);
            if (strlen($withMiddle) >= self::MIN_LENGTH && ! $this->exists($withMiddle)) {
                return $withMiddle;
            }
        }

        $suffix = 2;
        while ($this->exists($base.$suffix)) {
            $suffix++;
        }

        return $base.$suffix;
    }

    /**
     * Shared Laravel validation rules for username fields across all controllers.
     */
    public function validationRules(?int $ignoreUserId = null, bool $required = false): array
    {
        $uniqueRule = Rule::unique('tbl_users', 'username');
        if ($ignoreUserId !== null) {
            $uniqueRule = $uniqueRule->ignore($ignoreUserId, 'user_id');
        }

        return [
            $required ? 'required' : 'nullable',
            'string',
            'min:'.self::MIN_LENGTH,
            'max:'.self::MAX_LENGTH,
            'regex:'.self::REGEX,
            $uniqueRule,
        ];
    }

    public function validationMessages(): array
    {
        return [
            'username.regex' => self::REGEX_MESSAGE,
        ];
    }

    private function exists(string $username): bool
    {
        return User::whereRaw('LOWER(username) = ?', [strtolower($username)])->exists();
    }
}
