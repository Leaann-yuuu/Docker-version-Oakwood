import { useEffect, useRef, useState } from "react";
import { buildLaravelEventsUrl } from "../config/endpoints";
import GateAccessService from "../services/GateAccessService";

export interface RealtimeSnapshot {
    unread_notifications: number;
    latest_notification_id: number | null;
    gate_status: string;
    latest_gate_log_id: number | null;
    timestamp?: string;
}

/**
 * Subscribes to Laravel's Server-Sent Events stream (`/api/events/stream`)
 * for instant notification badge and gate status updates without 5-second polling.
 * Falls back gracefully to a lightweight fetch if EventSource is unavailable.
 */
export function useRealtimeEvents() {
    const [unreadCount, setUnreadCount] = useState(0);
    const [gateStatus, setGateStatus] = useState<string>("closed");
    const lastGateLogIdRef = useRef<number | null>(null);

    useEffect(() => {
        const fetchOnce = () => {
            GateAccessService.loadNotifications(1)
                .then((res) => {
                    const items = res.data.notifications.data ?? [];
                    const unread = items.filter((item: { is_read?: boolean }) => !item.is_read).length;
                    setUnreadCount(unread);
                })
                .catch(() => {
                    // Ignore transient network failures
                });
        };

        window.addEventListener("notifications_updated", fetchOnce);

        const token = localStorage.getItem("token");
        if (!token || typeof EventSource === "undefined") {
            fetchOnce();
            const fallbackId = window.setInterval(fetchOnce, 15000);
            return () => {
                window.clearInterval(fallbackId);
                window.removeEventListener("notifications_updated", fetchOnce);
            };
        }

        let fallbackInterval: number | null = null;
        let errorCount = 0;
        const es = new EventSource(buildLaravelEventsUrl(token));

        const handleUpdate = (event: MessageEvent) => {
            errorCount = 0;
            if (fallbackInterval !== null) {
                window.clearInterval(fallbackInterval);
                fallbackInterval = null;
            }
            try {
                const data = JSON.parse(event.data) as RealtimeSnapshot;
                if (typeof data.unread_notifications === "number") {
                    setUnreadCount(data.unread_notifications);
                }
                if (typeof data.gate_status === "string") {
                    setGateStatus(data.gate_status);
                }
                if (
                    data.latest_gate_log_id !== null &&
                    lastGateLogIdRef.current !== null &&
                    data.latest_gate_log_id !== lastGateLogIdRef.current
                ) {
                    window.dispatchEvent(new CustomEvent("realtime_gate_update", { detail: data }));
                }
                lastGateLogIdRef.current = data.latest_gate_log_id ?? lastGateLogIdRef.current;
            } catch {
                // Ignore malformed SSE payload
            }
        };

        es.addEventListener("update", handleUpdate as EventListener);

        es.onerror = () => {
            errorCount += 1;
            // After repeated SSE failures, start a gentle fallback poll until SSE recovers
            if (errorCount >= 3 && fallbackInterval === null) {
                fetchOnce();
                fallbackInterval = window.setInterval(fetchOnce, 15000);
            }
        };

        return () => {
            es.removeEventListener("update", handleUpdate as EventListener);
            es.close();
            if (fallbackInterval !== null) {
                window.clearInterval(fallbackInterval);
            }
            window.removeEventListener("notifications_updated", fetchOnce);
        };
    }, []);

    return { unreadCount, gateStatus };
}
