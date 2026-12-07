/**
 * Centralized API, storage, capture, and LPR stream endpoint helpers.
 * Works seamlessly across:
 *  - Local Dev Mode (`npm run dev` -> http://127.0.0.1:8080/api & :5000)
 *  - Local Docker + Nginx (`VITE_API_URL=/api` -> same-origin /api, /storage, /stream, /events)
 *  - Cloud Deployment (`VITE_API_URL=https://api.example.com/api`)
 */

export const API_BASE = (import.meta.env.VITE_API_URL ?? "http://127.0.0.1:8080/api").replace(/\/+$/, "");

export const BACKEND_ORIGIN = API_BASE.replace(/\/api\/?$/, "");

export const resolveLprOrigin = (): string => {
    if (import.meta.env.VITE_LPR_URL) {
        return String(import.meta.env.VITE_LPR_URL).replace(/\/+$/, "");
    }
    if (API_BASE.startsWith("/")) {
        return "";
    }
    const host =
        typeof window !== "undefined" && window.location.hostname
            ? window.location.hostname
            : "127.0.0.1";
    return `http://${host}:5000`;
};

export const resolveProfilePictureUrl = (path?: string | null): string | null => {
    if (!path) return null;
    if (
        path.startsWith("http://") ||
        path.startsWith("https://") ||
        path.startsWith("data:") ||
        path.startsWith("blob:")
    ) {
        return path;
    }
    const cleanPath = path.replace(/^\/+/, "").replace(/^public\//, "");
    if (cleanPath.startsWith("storage/")) {
        return `${BACKEND_ORIGIN}/${cleanPath}`;
    }
    return `${BACKEND_ORIGIN}/storage/${cleanPath}`;
};

export const resolveDocumentUrl = (path?: string | null): string | null => {
    if (!path) return null;
    if (path.startsWith("http://") || path.startsWith("https://")) return path;
    if (path.startsWith("/api/")) return `${BACKEND_ORIGIN}${path}`;
    const clean = path.replace(/^\/+/, "");
    if (clean.startsWith("img/vehicles/or_cr/")) {
        return `${BACKEND_ORIGIN}/api/resident-documents/or_cr/${clean.split("/").pop()}`;
    }
    if (clean.startsWith("img/vehicles/license/")) {
        return `${BACKEND_ORIGIN}/api/resident-documents/license/${clean.split("/").pop()}`;
    }
    return `${BACKEND_ORIGIN}/storage/${clean}`;
};

export const resolveCaptureUrl = (url?: string | null): string => {
    if (!url) return "";
    const cleanUrl = url.trim();
    if (cleanUrl.includes("/api/gate/captures/")) {
        if (cleanUrl.startsWith("http://localhost/") && !cleanUrl.startsWith("http://localhost:")) {
            return cleanUrl.replace("http://localhost", BACKEND_ORIGIN);
        }
        return cleanUrl;
    }
    const filename = cleanUrl.split("/").pop();
    if (!filename) return "";
    return `${API_BASE}/gate/captures/${filename}`;
};

export const buildLaravelEventsUrl = (token: string): string => {
    const params = new URLSearchParams({ token });
    return `${API_BASE}/events/stream?${params.toString()}`;
};

export const buildLprEventsUrl = (): string => `${resolveLprOrigin()}/events`;

export const buildLprDetectionsUrl = (): string => `${resolveLprOrigin()}/detections`;
