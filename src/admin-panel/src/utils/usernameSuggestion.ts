/**
 * Pure client-side username suggestion helper mirroring App\Services\UsernameService.
 * Produces deterministic, human-friendly usernames like "juan.santos" with zero randomness.
 */
export function sanitizeNameSegment(value: string): string {
    return value
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .toLowerCase()
        .replace(/[^a-z0-9]/g, "");
}

export function suggestUsername(firstName: string, lastName: string): string {
    const first = sanitizeNameSegment(firstName).slice(0, 20);
    const last = sanitizeNameSegment(lastName).slice(0, 20);

    if (first && last) {
        return `${first}.${last}`;
    }

    return first || last;
}

export function sanitizeUsernameInput(value: string): string {
    return value
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .toLowerCase()
        .replace(/[^a-z0-9._-]/g, "");
}
