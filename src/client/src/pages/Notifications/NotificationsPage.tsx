import { useEffect, useState, type FormEvent } from "react";
import { createPortal } from "react-dom";
import GateAccessService from "../../services/GateAccessService";
import type { AnnouncementItem, NotificationItem, UpdateRequestItem } from "../../interfaces/GateInterface";
import { resolveDocumentUrl } from "../../config/endpoints";
import { useAuth } from "../../contexts/AuthContext";

interface RegistrationApprovalPayload {
  full_name?: string;
  name?: string;
  username?: string;
  email?: string;
  role?: string;
  contact_number?: string;
  birth_date?: string;
  vehicle_type?: string;
  plate_number?: string;
  or_cr_image?: string | null;
  valid_id_image?: string | null;
}

const parseRegistrationPayload = (notification?: NotificationItem | null): RegistrationApprovalPayload | null => {
  if (!notification) return null;
  const raw = (notification.message ?? "").trim();
  const isRegType = notification.type === "registration_approval";
  if (!isRegType && !raw.startsWith("{")) return null;
  try {
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
      if (isRegType || "target_user_id" in parsed || "or_cr_image" in parsed || "valid_id_image" in parsed) {
        return parsed as RegistrationApprovalPayload;
      }
    }
  } catch {
    // Not valid JSON
  }
  return null;
};

const formatRoleBadge = (role?: string) => {
  if (!role) return "Applicant";
  if (role === "security_guard" || role === "guard") return "Security Guard";
  if (role === "admin") return "Administrator";
  return "Resident";
};

const formatRegistrationSummary = (payload: RegistrationApprovalPayload): string => {
  const applicant = payload.full_name || payload.name || payload.username || "New applicant";
  const roleLabel = formatRoleBadge(payload.role);
  const parts = [`${roleLabel} registration from ${applicant}`];
  if (payload.email) parts.push(`(${payload.email})`);
  if (payload.plate_number) parts.push(`• Plate: ${payload.plate_number}`);
  return parts.join(" ");
};

const ClientNotificationsSkeleton = () => (
  <div className="animate-pulse space-y-4">
    {[1, 2, 3].map((i) => (
      <div key={i} className="rounded-lg border border-zinc-200 p-4 dark:border-zinc-700 bg-white dark:bg-zinc-800 space-y-3">
        <div className="flex items-start justify-between gap-4">
          <div className="flex-1 space-y-2">
            <div className="h-5 w-48 rounded bg-zinc-200 dark:bg-zinc-700" />
            <div className="h-4 w-72 rounded bg-zinc-200 dark:bg-zinc-700" />
            <div className="h-3.5 w-32 rounded bg-zinc-200 dark:bg-zinc-700" />
          </div>
          <div className="h-8 w-24 rounded bg-zinc-200 dark:bg-zinc-700" />
        </div>
      </div>
    ))}
  </div>
);

const formatDateTime = (dateString?: string) => {
  if (!dateString) return "N/A";
  try {
    const d = new Date(dateString);
    return isNaN(d.getTime())
      ? dateString
      : d.toLocaleString("en-US", {
          month: "short",
          day: "numeric",
          year: "numeric",
          hour: "numeric",
          minute: "2-digit",
          hour12: true,
        });
  } catch {
    return dateString;
  }
};

const formatDateOnly = (dateString?: string) => {
  if (!dateString) return "N/A";
  try {
    const d = new Date(dateString);
    return isNaN(d.getTime())
      ? dateString
      : d.toLocaleDateString("en-US", {
          month: "long",
          day: "numeric",
          year: "numeric",
        });
  } catch {
    return dateString;
  }
};

const getResidentName = (request?: UpdateRequestItem | null) => {
  if (!request?.resident) return "Subdivision Resident";
  const r = request.resident;
  const full = `${r.first_name || ""} ${r.last_name || ""}`.trim();
  return full || r.username || "Resident";
};

const NotificationsPage = () => {
    const { isAdmin } = useAuth();
    const [items, setItems] = useState<NotificationItem[]>([]);
    const [allRequests, setAllRequests] = useState<UpdateRequestItem[]>([]);
    const [announcements, setAnnouncements] = useState<AnnouncementItem[]>([]);
    const [showAnnounceModal, setShowAnnounceModal] = useState(false);
    const [annTitle, setAnnTitle] = useState("");
    const [annMessage, setAnnMessage] = useState("");
    const [annPriority, setAnnPriority] = useState<"info" | "warning" | "urgent">("info");
    const [annExpiresAt, setAnnExpiresAt] = useState("");
    const [annSending, setAnnSending] = useState(false);

    const [loading, setLoading] = useState(true);
    const [statusFilter, setStatusFilter] = useState<"approved" | "rejected" | null>(null);

    // Detail modal state
    const [selectedNotification, setSelectedNotification] = useState<NotificationItem | null>(null);
    const [selectedRequest, setSelectedRequest] = useState<UpdateRequestItem | null>(null);
    const [loadingDetails, setLoadingDetails] = useState(false);
    const [processingRegId, setProcessingRegId] = useState<number | null>(null);
    const [actionFeedback, setActionFeedback] = useState<{ type: "success" | "error"; text: string } | null>(null);

    const load = () => {
        setLoading(true);
        Promise.all([
            GateAccessService.loadNotifications(1),
            GateAccessService.loadUpdateRequests(1),
            GateAccessService.loadAnnouncements().catch(() => ({ data: { announcements: [] } })),
        ])
            .then(([notifRes, reqRes, annRes]) => {
                setItems(notifRes.data.notifications.data ?? []);
                setAllRequests(reqRes.data.requests.data ?? []);
                setAnnouncements(annRes.data?.announcements ?? []);
            })
            .catch((e) => console.error(e))
            .finally(() => setLoading(false));
    };

    const handleBroadcastAnnouncement = async (e: FormEvent) => {
        e.preventDefault();
        if (!annTitle.trim() || !annMessage.trim()) return;
        setAnnSending(true);
        try {
            const res = await GateAccessService.createAnnouncement({
                title: annTitle.trim(),
                message: annMessage.trim(),
                priority: annPriority,
                expires_at: annExpiresAt ? annExpiresAt : null,
            });
            setActionFeedback({
                type: "success",
                text: res.data?.message || "HOA Announcement broadcast to residents.",
            });
            setShowAnnounceModal(false);
            setAnnTitle("");
            setAnnMessage("");
            setAnnPriority("info");
            setAnnExpiresAt("");
            load();
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            setActionFeedback({
                type: "error",
                text: axiosErr.response?.data?.message || "Failed to broadcast announcement.",
            });
        } finally {
            setAnnSending(false);
        }
    };

    const handleDeleteAnnouncement = async (id: number) => {
        try {
            await GateAccessService.deleteAnnouncement(id);
            setAnnouncements((prev) => prev.filter((a) => a.announcement_id !== id));
        } catch {
            setActionFeedback({ type: "error", text: "Failed to remove announcement." });
        }
    };

    useEffect(() => {
        load();
    }, []);

    const handleMarkAllRead = async () => {
        setLoading(true);
        await GateAccessService.markAllNotificationsRead();
        load();
        window.dispatchEvent(new Event('notifications_updated'));
        setLoading(false);
    };

    const markRead = async (id: number) => {
        setLoading(true);
        await GateAccessService.markNotificationRead(id);
        load();
        window.dispatchEvent(new Event('notifications_updated'));
    };

    const deleteNotification = async (id: number) => {
        setLoading(true);
        try {
            await GateAccessService.deleteNotification(id);
            window.dispatchEvent(new Event('notifications_updated'));
        } catch (e) {
            console.error(e);
        } finally {
            load();
        }
    };

    const deleteProcessedHistory = async () => {
        if (!confirm("Are you sure you want to delete all processed history notifications?")) return;
        setLoading(true);
        try {
            const readItems = items.filter((item) => item.is_read);
            await Promise.all(readItems.map((item) => GateAccessService.deleteNotification(item.notification_id)));
            window.dispatchEvent(new Event('notifications_updated'));
        } catch (e) {
            console.error(e);
        } finally {
            load();
        }
    };

    const reviewRequest = async (requestId: number, status: "approved" | "rejected", notificationId: number) => {
        setLoading(true);
        try {
            await GateAccessService.reviewUpdateRequest(requestId, { status });
            await GateAccessService.markNotificationRead(notificationId);
            window.dispatchEvent(new Event('notifications_updated'));
            if (selectedRequest && selectedRequest.update_request_id === requestId) {
                setSelectedRequest({ ...selectedRequest, status });
            }
        } catch (e) {
            console.error(e);
        } finally {
            load();
            setSelectedNotification(null);
        }
    };

    const handleRegistrationAction = async (notificationId: number, action: "approve" | "reject") => {
        if (action === "reject" && !confirm("Reject this registration request and remove the pending account?")) {
            return;
        }
        setProcessingRegId(notificationId);
        setActionFeedback(null);
        try {
            const res =
                action === "approve"
                    ? await GateAccessService.approveRegistrationNotification(notificationId)
                    : await GateAccessService.rejectRegistrationNotification(notificationId);
            setActionFeedback({
                type: "success",
                text: res.data?.message || (action === "approve" ? "Account approved." : "Registration rejected."),
            });
            window.dispatchEvent(new Event("notifications_updated"));
            setSelectedNotification(null);
            load();
        } catch (err: any) {
            setActionFeedback({
                type: "error",
                text: err?.response?.data?.message || "Failed to process registration action.",
            });
        } finally {
            setProcessingRegId(null);
        }
    };

    const handleOpenDetails = async (notification: NotificationItem) => {
        setSelectedNotification(notification);

        // Mark as read automatically when opening details
        if (!notification.is_read) {
            try {
                await GateAccessService.markNotificationRead(notification.notification_id);
                window.dispatchEvent(new Event('notifications_updated'));
                setItems((prev) =>
                    prev.map((n) =>
                        n.notification_id === notification.notification_id
                            ? { ...n, is_read: true }
                            : n
                    )
                );
            } catch (_) {}
        }

        const requestIdMatch = notification.message.match(/\[REQUEST_ID:(\d+)\]/);
        let requestId = requestIdMatch ? parseInt(requestIdMatch[1], 10) : null;

        if (!requestId && (notification.title.includes("Guest Access") || notification.title.includes("Request"))) {
            const matchedReq = allRequests.find((r) =>
                (notification.message.toLowerCase().includes(r.requested_changes?.guest_name?.toLowerCase() ?? "___xyz___")) ||
                (notification.user_id && r.user_id === notification.user_id)
            );
            if (matchedReq) {
                requestId = matchedReq.update_request_id;
            }
        }

        if (requestId) {
            const existing = allRequests.find((r) => r.update_request_id === requestId);
            if (existing) {
                setSelectedRequest(existing);
            } else {
                setLoadingDetails(true);
                try {
                    const res = await GateAccessService.getRequestDetails(requestId);
                    if (res.data?.request) {
                        setSelectedRequest(res.data.request);
                    }
                } catch (e) {
                    console.error("Failed to load request details:", e);
                } finally {
                    setLoadingDetails(false);
                }
            }
        } else {
            setSelectedRequest(null);
        }
    };

    const displayedItems = items.filter((item) => {
        if (!statusFilter) return true;

        const requestIdMatch = item.message.match(/\[REQUEST_ID:(\d+)\]/);
        let requestId = requestIdMatch ? parseInt(requestIdMatch[1], 10) : null;
        if (!requestId) {
            const matchedReq = allRequests.find((r) =>
                (item.message.toLowerCase().includes(r.requested_changes?.guest_name?.toLowerCase() ?? "___xyz___")) ||
                (item.user_id && r.user_id === item.user_id)
            );
            if (matchedReq) requestId = matchedReq.update_request_id;
        }

        const matchedReq = requestId ? allRequests.find((r) => r.update_request_id === requestId) : null;
        const status = (matchedReq?.status || (item.message.toLowerCase().includes("approved") ? "approved" : (item.message.toLowerCase().includes("rejected") ? "rejected" : "pending"))).toLowerCase();

        return status === statusFilter;
    });

    return (
        <div className="space-y-6">
            <div className="flex flex-wrap items-center justify-between gap-4">
                <div>
                    <h2 className="text-2xl font-bold text-zinc-900 dark:text-zinc-100">
                        Notifications
                    </h2>
                    <p className="text-sm text-zinc-600 dark:text-zinc-400">
                        View gate security alerts and guest pass requests
                    </p>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                    {isAdmin && (
                        <button
                            type="button"
                            onClick={() => setShowAnnounceModal(true)}
                            className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-emerald-500 active:scale-95 cursor-pointer"
                        >
                            📢 Broadcast HOA Notice
                        </button>
                    )}

                    <button
                        type="button"
                        onClick={() => setStatusFilter(statusFilter === "approved" ? null : "approved")}
                        className={`inline-flex items-center gap-1.5 rounded-lg px-4 py-1.5 text-xs font-semibold shadow-sm transition active:scale-95 ${
                            statusFilter === "approved"
                                ? "bg-emerald-600 text-white ring-2 ring-emerald-400"
                                : "bg-emerald-600 text-white hover:bg-emerald-700 dark:bg-emerald-600 dark:hover:bg-emerald-500"
                        }`}
                    >
                        ✓ Approved Pass
                    </button>

                    <button
                        type="button"
                        onClick={() => setStatusFilter(statusFilter === "rejected" ? null : "rejected")}
                        className={`inline-flex items-center gap-1.5 rounded-lg px-4 py-1.5 text-xs font-semibold shadow-sm transition active:scale-95 ${
                            statusFilter === "rejected"
                                ? "bg-rose-600 text-white ring-2 ring-rose-400"
                                : "bg-rose-600 text-white hover:bg-rose-700 dark:bg-rose-600 dark:hover:bg-rose-500"
                        }`}
                    >
                        ✕ Disapproved
                    </button>

                    <button
                        type="button"
                        onClick={deleteProcessedHistory}
                        title="Clear History Log"
                        className="inline-flex items-center gap-1.5 rounded-lg bg-amber-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-amber-700 active:scale-95 dark:bg-amber-600 dark:hover:bg-amber-500"
                    >
                        🗑️ Trash History
                    </button>

                    {statusFilter && (
                        <button
                            type="button"
                            onClick={() => setStatusFilter(null)}
                            className="ml-1 text-xs text-zinc-400 hover:underline"
                        >
                            Clear Filter
                        </button>
                    )}

                    {items.some((item) => !item.is_read) && (
                        <button type="button" onClick={handleMarkAllRead} className="ml-2 text-xs font-semibold text-blue-600 hover:underline dark:text-blue-400">Mark all as read</button>
                    )}
                </div>
            </div>

            {actionFeedback && (
                <div
                    className={`flex items-center justify-between rounded-xl border px-4 py-3 text-sm font-medium ${
                        actionFeedback.type === "success"
                            ? "border-emerald-200 bg-emerald-50 text-emerald-800 dark:border-emerald-800/60 dark:bg-emerald-950/40 dark:text-emerald-300"
                            : "border-rose-200 bg-rose-50 text-rose-800 dark:border-rose-800/60 dark:bg-rose-950/40 dark:text-rose-300"
                    }`}
                >
                    <span>{actionFeedback.text}</span>
                    <button
                        type="button"
                        onClick={() => setActionFeedback(null)}
                        className="ml-4 text-xs opacity-70 hover:opacity-100"
                    >
                        ✕
                    </button>
                    {actionFeedback.type === "error" && (
                        <button
                            type="button"
                            onClick={() => setActionFeedback(null)}
                            className="ml-4 text-xs opacity-70 hover:opacity-100 cursor-pointer"
                        >
                            Dismiss
                        </button>
                    )}
                </div>
            )}

            {/* HOA Announcements Section */}
            <div className="rounded-xl border border-zinc-200 bg-white p-4 shadow-xs dark:border-zinc-700 dark:bg-zinc-800 space-y-3">
                <div className="flex items-center justify-between">
                    <div>
                        <h3 className="text-sm font-bold text-zinc-900 dark:text-zinc-100">
                            HOA Subdivision Announcements ({announcements.length})
                        </h3>
                        <p className="text-xs text-zinc-500 dark:text-zinc-400">
                            Active notices pinned on residents&apos; mobile Home screen &amp; sent via push alerts
                        </p>
                    </div>
                </div>
                {announcements.length > 0 ? (
                    <div className="grid gap-3 md:grid-cols-2">
                        {announcements.map((ann) => {
                            const badgeCls =
                                ann.priority === "urgent"
                                    ? "bg-rose-500/15 text-rose-600 dark:text-rose-400 border-rose-500/30"
                                    : ann.priority === "warning"
                                        ? "bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30"
                                        : "bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30";
                            return (
                                <div
                                    key={ann.announcement_id}
                                    className="rounded-xl border border-zinc-200 bg-zinc-50/70 p-3.5 dark:border-zinc-700 dark:bg-zinc-900/50 space-y-1.5"
                                >
                                    <div className="flex items-start justify-between gap-2">
                                        <div className="flex items-center gap-2">
                                            <span className={`rounded-full border px-2 py-0.5 text-[10px] font-bold uppercase ${badgeCls}`}>
                                                {ann.priority}
                                            </span>
                                            <h4 className="text-sm font-bold text-zinc-900 dark:text-zinc-100">
                                                {ann.title}
                                            </h4>
                                        </div>
                                        {isAdmin && (
                                            <button
                                                type="button"
                                                onClick={() => handleDeleteAnnouncement(ann.announcement_id)}
                                                className="text-xs font-semibold text-rose-500 hover:text-rose-400 cursor-pointer"
                                            >
                                                Remove
                                            </button>
                                        )}
                                    </div>
                                    <p className="text-xs text-zinc-600 dark:text-zinc-300 whitespace-pre-line">
                                        {ann.message}
                                    </p>
                                    <p className="text-[11px] text-zinc-400">
                                        Posted {formatDateTime(ann.created_at)}
                                        {ann.expires_at ? ` • Expires ${formatDateOnly(ann.expires_at)}` : ""}
                                    </p>
                                </div>
                            );
                        })}
                    </div>
                ) : (
                    <p className="text-xs text-zinc-500 dark:text-zinc-400">
                        No active HOA notices right now.
                    </p>
                )}
            </div>

            {showAnnounceModal && createPortal(
                <div className="fixed inset-0 z-[100001] flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
                    <div className="w-full max-w-lg rounded-2xl border border-zinc-200 bg-white p-6 shadow-2xl dark:border-zinc-800 dark:bg-[#18181b] text-zinc-900 dark:text-zinc-100 space-y-4">
                        <div className="flex items-center justify-between border-b border-zinc-200 pb-3 dark:border-zinc-800">
                            <div>
                                <h3 className="text-lg font-bold">Broadcast HOA Announcement</h3>
                                <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                    Sends an instant push notification to all active homeowners and pins it on their Home screen.
                                </p>
                            </div>
                            <button
                                type="button"
                                onClick={() => setShowAnnounceModal(false)}
                                className="rounded-lg p-1.5 text-zinc-400 hover:bg-zinc-100 dark:hover:bg-zinc-800 cursor-pointer"
                            >
                                ✕
                            </button>
                        </div>
                        <form onSubmit={handleBroadcastAnnouncement} className="space-y-4">
                            <label className="block space-y-1">
                                <span className="text-xs font-semibold text-zinc-600 dark:text-zinc-400">Title *</span>
                                <input
                                    required
                                    maxLength={150}
                                    value={annTitle}
                                    onChange={(e) => setAnnTitle(e.target.value)}
                                    placeholder="e.g. Scheduled Water Maintenance Tomorrow"
                                    className="w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                />
                            </label>
                            <div className="grid gap-3 sm:grid-cols-2">
                                <label className="block space-y-1">
                                    <span className="text-xs font-semibold text-zinc-600 dark:text-zinc-400">Priority</span>
                                    <select
                                        value={annPriority}
                                        onChange={(e) => setAnnPriority(e.target.value as "info" | "warning" | "urgent")}
                                        className="w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                    >
                                        <option value="info">Info (General Notice)</option>
                                        <option value="warning">Warning (Maintenance / Utility)</option>
                                        <option value="urgent">Urgent (Security / Emergency)</option>
                                    </select>
                                </label>
                                <label className="block space-y-1">
                                    <span className="text-xs font-semibold text-zinc-600 dark:text-zinc-400">Expires On (Optional)</span>
                                    <input
                                        type="date"
                                        value={annExpiresAt}
                                        onChange={(e) => setAnnExpiresAt(e.target.value)}
                                        className="w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                    />
                                </label>
                            </div>
                            <label className="block space-y-1">
                                <span className="text-xs font-semibold text-zinc-600 dark:text-zinc-400">Message *</span>
                                <textarea
                                    required
                                    rows={4}
                                    maxLength={2000}
                                    value={annMessage}
                                    onChange={(e) => setAnnMessage(e.target.value)}
                                    placeholder="Write the subdivision announcement details here..."
                                    className="w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                />
                            </label>
                            <div className="flex justify-end gap-2 pt-2">
                                <button
                                    type="button"
                                    onClick={() => setShowAnnounceModal(false)}
                                    disabled={annSending}
                                    className="rounded-lg border border-zinc-300 bg-white px-4 py-2 text-xs font-semibold text-zinc-700 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 cursor-pointer"
                                >
                                    Cancel
                                </button>
                                <button
                                    type="submit"
                                    disabled={annSending}
                                    className="rounded-lg bg-emerald-600 px-5 py-2 text-xs font-semibold text-white hover:bg-emerald-500 disabled:opacity-50 cursor-pointer"
                                >
                                    {annSending ? "Broadcasting..." : "Send to All Residents"}
                                </button>
                            </div>
                        </form>
                    </div>
                </div>,
                document.body
            )}

            {loading ? <ClientNotificationsSkeleton /> : (
                <div className="space-y-4">
                    {displayedItems.length > 0 ? displayedItems.map((notification) => {
                        const regPayload = parseRegistrationPayload(notification);
                        const requestIdMatch = !regPayload ? notification.message.match(/\[REQUEST_ID:(\d+)\]/) : null;
                        let requestId = requestIdMatch ? parseInt(requestIdMatch[1], 10) : null;

                        if (!regPayload && !requestId && (notification.title.includes("Guest Access") || notification.title.includes("Request"))) {
                            const matchedReq = allRequests.find((r) =>
                                (notification.message.toLowerCase().includes(r.requested_changes?.guest_name?.toLowerCase() ?? "___xyz___")) ||
                                (notification.user_id && r.user_id === notification.user_id)
                            );
                            if (matchedReq) {
                                requestId = matchedReq.update_request_id;
                            }
                        }

                        const matchedReq = requestId ? allRequests.find((r) => r.update_request_id === requestId) : null;
                        const reqStatus = matchedReq ? matchedReq.status.toLowerCase() : (notification.message.toLowerCase().includes("approved") ? "approved" : (notification.message.toLowerCase().includes("rejected") ? "rejected" : "pending"));
                        const isPending = reqStatus === "pending";

                        const cleanMessage = regPayload
                            ? formatRegistrationSummary(regPayload)
                            : notification.message.replace(/\s*\[REQUEST_ID:\d+\]/, '');

                        return (
                            <div
                                key={notification.notification_id}
                                onClick={() => handleOpenDetails(notification)}
                                className={`group rounded-xl border p-4 transition-all duration-200 cursor-pointer hover:border-blue-400 dark:hover:border-blue-500 hover:shadow-md ${
                                    notification.is_read
                                        ? "border-zinc-200 bg-white dark:border-zinc-700 dark:bg-zinc-800"
                                        : "border-blue-300/80 bg-blue-50/70 dark:border-blue-700/60 dark:bg-blue-900/20"
                                }`}
                            >
                                <div className="flex items-start justify-between gap-4">
                                    <div className="flex-1">
                                        <div className="flex flex-wrap items-center justify-between gap-2">
                                            <div className="flex items-center gap-2">
                                                <h3 className="font-semibold text-zinc-900 transition-colors group-hover:text-blue-600 dark:text-zinc-100 dark:group-hover:text-blue-400">
                                                    {notification.title}
                                                </h3>
                                                {!notification.is_read ? (
                                                    <span className="h-2 w-2 rounded-full bg-blue-500 animate-pulse" />
                                                ) : (
                                                    <span className="rounded bg-zinc-100 px-2 py-0.5 text-[10px] font-semibold text-zinc-500 dark:bg-zinc-700 dark:text-zinc-400">
                                                        HISTORY LOG
                                                    </span>
                                                )}
                                            </div>

                                            {/* Action Buttons OR Status Badge + Details + Trash Icon */}
                                            <div className="flex flex-wrap items-center gap-2" onClick={(e) => e.stopPropagation()}>
                                                {/* Details Button */}
                                                <button
                                                    type="button"
                                                    onClick={() => handleOpenDetails(notification)}
                                                    className="inline-flex items-center gap-1.5 rounded-lg border border-blue-200 bg-blue-50 px-3 py-1.5 text-xs font-semibold text-blue-600 transition hover:bg-blue-100 active:scale-95 dark:border-blue-800 dark:bg-blue-950/40 dark:text-blue-400 dark:hover:bg-blue-900/60"
                                                >
                                                    <svg className="h-3.5 w-3.5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                                                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z" />
                                                    </svg>
                                                    Details
                                                </button>

                                                {regPayload ? (
                                                    <>
                                                        <button
                                                            type="button"
                                                            disabled={processingRegId === notification.notification_id}
                                                            onClick={() => handleRegistrationAction(notification.notification_id, "approve")}
                                                            className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-emerald-700 active:scale-95 disabled:opacity-50"
                                                        >
                                                            {processingRegId === notification.notification_id ? "Processing..." : "✓ Approve"}
                                                        </button>
                                                        <button
                                                            type="button"
                                                            disabled={processingRegId === notification.notification_id}
                                                            onClick={() => handleRegistrationAction(notification.notification_id, "reject")}
                                                            className="inline-flex items-center gap-1.5 rounded-lg bg-rose-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-rose-700 active:scale-95 disabled:opacity-50"
                                                        >
                                                            ✕ Reject
                                                        </button>
                                                    </>
                                                ) : requestId && isPending ? (
                                                    <>
                                                        <button
                                                            type="button"
                                                            onClick={() => reviewRequest(requestId!, "approved", notification.notification_id)}
                                                            className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-emerald-700 active:scale-95"
                                                        >
                                                            ✓ Approve Pass
                                                        </button>
                                                        <button
                                                            type="button"
                                                            onClick={() => reviewRequest(requestId!, "rejected", notification.notification_id)}
                                                            className="inline-flex items-center gap-1.5 rounded-lg bg-rose-600 px-4 py-1.5 text-xs font-semibold text-white shadow-sm transition hover:bg-rose-700 active:scale-95"
                                                        >
                                                            ✕ Disapprove
                                                        </button>
                                                    </>
                                                ) : reqStatus === "approved" ? (
                                                    <span className="inline-flex items-center gap-1 rounded-lg border border-emerald-500/40 bg-emerald-500/10 px-3 py-1 text-xs font-bold text-emerald-600 dark:text-emerald-400">
                                                        ✓ APPROVED
                                                    </span>
                                                ) : reqStatus === "rejected" ? (
                                                    <span className="inline-flex items-center gap-1 rounded-lg border border-rose-500/40 bg-rose-500/10 px-3 py-1 text-xs font-bold text-rose-600 dark:text-rose-400">
                                                        ✕ DISAPPROVED
                                                    </span>
                                                ) : null}

                                                {/* Trash / Delete button for Notification item */}
                                                <button
                                                    type="button"
                                                    onClick={() => deleteNotification(notification.notification_id)}
                                                    title="Delete notification"
                                                    className="inline-flex items-center justify-center rounded-lg border border-zinc-200 bg-zinc-50 p-1.5 text-zinc-500 transition hover:border-rose-300 hover:bg-rose-50 hover:text-rose-600 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-400 dark:hover:border-rose-900/50 dark:hover:bg-rose-950/40 dark:hover:text-rose-400"
                                                >
                                                    🗑️
                                                </button>
                                            </div>
                                        </div>

                                        <p className="mt-1.5 text-sm text-zinc-600 dark:text-zinc-300">{cleanMessage}</p>
                                        <div className="mt-2 flex items-center justify-between text-xs text-zinc-400">
                                            <span>{formatDateTime(notification.created_at)}</span>
                                            <span className="text-blue-500 font-medium group-hover:underline flex items-center gap-1">
                                                Click to view full details
                                                <svg className="h-3 w-3" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                                                </svg>
                                            </span>
                                        </div>
                                    </div>

                                    {!notification.is_read && (
                                        <button
                                            type="button"
                                            onClick={(e) => {
                                                e.stopPropagation();
                                                markRead(notification.notification_id);
                                            }}
                                            className="shrink-0 rounded-lg px-3 py-1 text-xs font-medium text-blue-600 hover:bg-blue-100 dark:text-blue-400 dark:hover:bg-blue-900/30"
                                        >
                                            Mark Read
                                        </button>
                                    )}
                                </div>
                            </div>
                        );
                    }) : (
                        <div className="rounded-xl border border-zinc-200 py-8 text-center text-zinc-500 dark:border-zinc-700">
                            No notifications found
                        </div>
                    )}
                </div>
            )}

            {/* ── Guest Access Pass / Notification Details Modal ── */}
            {selectedNotification && createPortal(
                <div className="fixed inset-0 z-50 overflow-y-auto">
                    <div className="flex min-h-screen items-center justify-center p-4">
                        {/* Backdrop */}
                        <div
                            className="fixed inset-0 bg-black/60 backdrop-blur-xs transition-opacity"
                            onClick={() => setSelectedNotification(null)}
                        />

                        {/* Modal Container */}
                        <div className="relative w-full max-w-2xl rounded-2xl bg-white p-6 shadow-2xl transition-all dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800">
                            {/* Modal Header */}
                            <div className="flex items-start justify-between gap-4 border-b border-zinc-200 pb-4 dark:border-zinc-800">
                                <div className="flex items-center gap-3">
                                    <div className="flex h-11 w-11 items-center justify-center rounded-xl bg-emerald-100 text-emerald-700 dark:bg-emerald-500/20 dark:text-emerald-300">
                                        <svg className="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                                        </svg>
                                    </div>
                                    <div>
                                        <h3 className="text-lg font-bold text-zinc-900 dark:text-zinc-100">
                                            {selectedRequest
                                                ? "Guest Access Pass Request Details"
                                                : selectedNotification.title}
                                        </h3>
                                        <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                            {selectedRequest
                                                ? "Security gate clearance and visitor authorization"
                                                : "Security system alert notification"}
                                        </p>
                                    </div>
                                </div>

                                <div className="flex items-center gap-2">
                                    {selectedRequest && (
                                        <span
                                            className={`rounded-full px-3 py-1 text-xs font-bold uppercase tracking-wider ${
                                                selectedRequest.status === "approved"
                                                    ? "bg-emerald-100 text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300"
                                                    : selectedRequest.status === "rejected"
                                                    ? "bg-rose-100 text-rose-700 dark:bg-rose-900/40 dark:text-rose-300"
                                                    : "bg-amber-100 text-amber-700 dark:bg-amber-900/40 dark:text-amber-300"
                                            }`}
                                        >
                                            {selectedRequest.status}
                                        </span>
                                    )}
                                    <button
                                        type="button"
                                        onClick={() => setSelectedNotification(null)}
                                        className="rounded-lg p-1.5 text-zinc-400 hover:bg-zinc-100 hover:text-zinc-600 dark:hover:bg-zinc-800 dark:hover:text-zinc-200"
                                    >
                                        <svg className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                                        </svg>
                                    </button>
                                </div>
                            </div>

                            {/* Modal Body */}
                            <div className="mt-5 space-y-5 max-h-[70vh] overflow-y-auto pr-1">
                                {loadingDetails ? (
                                    <div className="py-12 text-center text-sm text-zinc-500">
                                        Loading request details...
                                    </div>
                                ) : selectedRequest ? (
                                    <>
                                        {/* Resident (Host) Section */}
                                        <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                            <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-blue-600 dark:text-blue-400 flex items-center gap-1.5">
                                                <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
                                                </svg>
                                                Host Resident Information
                                            </h4>
                                            <div className="grid gap-3 sm:grid-cols-2">
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">RESIDENT NAME</span>
                                                    <span className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">
                                                        {getResidentName(selectedRequest)}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">HOUSE / ADDRESS</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.resident?.address || "Registered Resident"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">CONTACT NUMBER</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.resident?.contact_number || "Not specified"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">DATE REQUESTED</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {formatDateTime(selectedRequest.created_at)}
                                                    </span>
                                                </div>
                                            </div>
                                        </div>

                                        {/* Guest Information Section */}
                                        <div className="rounded-xl border border-emerald-200/80 bg-emerald-50/50 p-4 dark:border-emerald-900/40 dark:bg-emerald-950/20">
                                            <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400 flex items-center gap-1.5">
                                                <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z" />
                                                </svg>
                                                Authorized Guest Details
                                            </h4>
                                            <div className="grid gap-3 sm:grid-cols-2">
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">GUEST FULL NAME</span>
                                                    <span className="text-sm font-bold text-zinc-900 dark:text-zinc-100">
                                                        {selectedRequest.requested_changes?.guest_name || "Visitor"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">AGE</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.guest_age
                                                            ? `${selectedRequest.requested_changes.guest_age} years old`
                                                            : "Not specified"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">CONTACT NUMBER</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.guest_contact_number || "Not specified"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">GUEST ADDRESS</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.guest_address || "Not specified"}
                                                    </span>
                                                </div>
                                            </div>
                                        </div>

                                        {/* Vehicle Information Section */}
                                        <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                            <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400 flex items-center gap-1.5">
                                                <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 16l-2-6H7L5 16m14 0a2 2 0 01-2 2H7a2 2 0 01-2-2m14 0H5m14 0a2 2 0 002-2v-3a2 2 0 00-2-2H5a2 2 0 00-2 2v3a2 2 0 002 2m2 4h.01M17 20h.01" />
                                                </svg>
                                                Vehicle Clearance Details
                                            </h4>
                                            <div className="grid gap-3 sm:grid-cols-3">
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">PLATE NUMBER</span>
                                                    <span className="inline-block mt-0.5 rounded-md border border-emerald-300 bg-emerald-50 px-2.5 py-1 font-plate text-sm font-bold text-emerald-700 dark:border-emerald-700/60 dark:bg-emerald-950/60 dark:text-emerald-300">
                                                        {selectedRequest.requested_changes?.guest_plate_number || "NO VEHICLE"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">CAR MODEL</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.guest_car_model || "Not specified"}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">CAR COLOR</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.guest_car_color || "Not specified"}
                                                    </span>
                                                </div>
                                            </div>
                                        </div>

                                        {/* Schedule & Reason Section */}
                                        <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                            <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400 flex items-center gap-1.5">
                                                <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z" />
                                                </svg>
                                                Access Schedule & Reason
                                            </h4>
                                            <div className="grid gap-3 sm:grid-cols-2">
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">EXPECTED ACCESS DATE</span>
                                                    <span className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">
                                                        {formatDateOnly(selectedRequest.requested_changes?.access_date)}
                                                    </span>
                                                </div>
                                                <div>
                                                    <span className="block text-[11px] font-semibold text-zinc-400">PURPOSE OF VISIT</span>
                                                    <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                        {selectedRequest.requested_changes?.access_reason || "Guest Access Pass Request"}
                                                    </span>
                                                </div>
                                            </div>
                                        </div>
                                    </>
                                ) : (() => {
                                    const regData = parseRegistrationPayload(selectedNotification);
                                    if (regData) {
                                        const orCrUrl = resolveDocumentUrl(regData.or_cr_image);
                                        const validIdUrl = resolveDocumentUrl(regData.valid_id_image);
                                        return (
                                            <div className="space-y-4">
                                                {/* Applicant Details */}
                                                <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                                    <div className="mb-3 flex items-center justify-between">
                                                        <h4 className="text-xs font-bold uppercase tracking-wider text-blue-600 dark:text-blue-400">
                                                            Applicant Information
                                                        </h4>
                                                        <span className="rounded-full bg-emerald-100 px-2.5 py-0.5 text-[11px] font-bold uppercase text-emerald-700 dark:bg-emerald-500/20 dark:text-emerald-300">
                                                            {formatRoleBadge(regData.role)}
                                                        </span>
                                                    </div>
                                                    <div className="grid gap-3 sm:grid-cols-2">
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">FULL NAME</span>
                                                            <span className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">
                                                                {regData.full_name || regData.name || regData.username || "N/A"}
                                                            </span>
                                                        </div>
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">USERNAME</span>
                                                            <span className="font-mono text-sm text-zinc-800 dark:text-zinc-200">
                                                                {regData.username || "Auto-generated"}
                                                            </span>
                                                        </div>
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">EMAIL ADDRESS</span>
                                                            <span className="text-sm text-zinc-800 dark:text-zinc-200 break-all">
                                                                {regData.email || "Not provided"}
                                                            </span>
                                                        </div>
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">CONTACT NUMBER</span>
                                                            <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                                {regData.contact_number || "Not provided"}
                                                            </span>
                                                        </div>
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">BIRTH DATE</span>
                                                            <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                                {regData.birth_date ? formatDateOnly(regData.birth_date) : "Not provided"}
                                                            </span>
                                                        </div>
                                                        <div>
                                                            <span className="block text-[11px] font-semibold text-zinc-400">SUBMITTED</span>
                                                            <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                                {formatDateTime(selectedNotification.created_at)}
                                                            </span>
                                                        </div>
                                                    </div>
                                                </div>

                                                {/* Vehicle Information */}
                                                {(regData.plate_number || regData.vehicle_type) && (
                                                    <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                                        <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
                                                            Vehicle Information
                                                        </h4>
                                                        <div className="grid gap-3 sm:grid-cols-2">
                                                            <div>
                                                                <span className="block text-[11px] font-semibold text-zinc-400">PLATE NUMBER</span>
                                                                <span className="inline-block mt-0.5 rounded-md border border-emerald-300 bg-emerald-50 px-2.5 py-1 font-plate text-sm font-bold text-emerald-700 dark:border-emerald-700/60 dark:bg-emerald-950/60 dark:text-emerald-300">
                                                                    {regData.plate_number || "N/A"}
                                                                </span>
                                                            </div>
                                                            <div>
                                                                <span className="block text-[11px] font-semibold text-zinc-400">VEHICLE TYPE / MODEL</span>
                                                                <span className="text-sm text-zinc-800 dark:text-zinc-200">
                                                                    {regData.vehicle_type || "Not specified"}
                                                                </span>
                                                            </div>
                                                        </div>
                                                    </div>
                                                )}

                                                {/* Verification Documents */}
                                                {(orCrUrl || validIdUrl) && (
                                                    <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-800/40">
                                                        <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-emerald-600 dark:text-emerald-400">
                                                            Verification Documents
                                                        </h4>
                                                        <div className="grid gap-4 sm:grid-cols-2">
                                                            {orCrUrl && (
                                                                <div>
                                                                    <span className="mb-1.5 block text-[11px] font-semibold text-zinc-400">OR / CR DOCUMENT</span>
                                                                    <a href={orCrUrl} target="_blank" rel="noopener noreferrer" className="block overflow-hidden rounded-lg border border-zinc-200 bg-white dark:border-zinc-700">
                                                                        <img src={orCrUrl} alt="OR/CR Document" className="h-40 w-full object-cover transition hover:scale-105" />
                                                                    </a>
                                                                </div>
                                                            )}
                                                            {validIdUrl && (
                                                                <div>
                                                                    <span className="mb-1.5 block text-[11px] font-semibold text-zinc-400">VALID ID / LICENSE</span>
                                                                    <a href={validIdUrl} target="_blank" rel="noopener noreferrer" className="block overflow-hidden rounded-lg border border-zinc-200 bg-white dark:border-zinc-700">
                                                                        <img src={validIdUrl} alt="Valid ID / Driver's License" className="h-40 w-full object-cover transition hover:scale-105" />
                                                                    </a>
                                                                </div>
                                                            )}
                                                        </div>
                                                    </div>
                                                )}

                                                <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                                    Approving this registration will activate the account and automatically email the login credentials to the applicant.
                                                </p>
                                            </div>
                                        );
                                    }

                                    return (
                                        /* General Notification Details (Non-Guest Pass) */
                                        <div className="space-y-4">
                                            <div className="rounded-xl border border-zinc-200 bg-zinc-50 p-4 dark:border-zinc-800 dark:bg-zinc-800/50">
                                                <span className="block text-xs font-semibold text-zinc-400">MESSAGE CONTENT</span>
                                                <p className="mt-1 text-sm text-zinc-800 dark:text-zinc-200 whitespace-pre-wrap leading-relaxed break-words">
                                                    {selectedNotification.message.replace(/\s*\[REQUEST_ID:\d+\]/, '')}
                                                </p>
                                            </div>

                                            <div className="flex items-center justify-between text-xs text-zinc-400">
                                                <span>Received: {formatDateTime(selectedNotification.created_at)}</span>
                                                <span>Notification ID: #{selectedNotification.notification_id}</span>
                                            </div>
                                        </div>
                                    );
                                })()}
                            </div>

                            {/* Modal Footer Actions */}
                            <div className="mt-6 flex flex-wrap items-center justify-between gap-3 border-t border-zinc-200 pt-4 dark:border-zinc-800">
                                <div className="text-xs text-zinc-400">
                                    {selectedRequest
                                        ? `Pass Request ID: #${selectedRequest.update_request_id}`
                                        : `Notification ID: #${selectedNotification.notification_id}`}
                                </div>

                                <div className="flex items-center gap-2">
                                    {parseRegistrationPayload(selectedNotification) && (
                                        <>
                                            <button
                                                type="button"
                                                disabled={processingRegId === selectedNotification.notification_id}
                                                onClick={() => handleRegistrationAction(selectedNotification.notification_id, "approve")}
                                                className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-emerald-700 active:scale-95 disabled:opacity-50"
                                            >
                                                {processingRegId === selectedNotification.notification_id ? "Approving..." : "✓ Approve Account"}
                                            </button>
                                            <button
                                                type="button"
                                                disabled={processingRegId === selectedNotification.notification_id}
                                                onClick={() => handleRegistrationAction(selectedNotification.notification_id, "reject")}
                                                className="inline-flex items-center gap-1.5 rounded-lg bg-rose-600 px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-rose-700 active:scale-95 disabled:opacity-50"
                                            >
                                                ✕ Reject
                                            </button>
                                        </>
                                    )}

                                    {selectedRequest && selectedRequest.status === "pending" && (
                                        <>
                                            <button
                                                type="button"
                                                onClick={() =>
                                                    reviewRequest(
                                                        selectedRequest.update_request_id,
                                                        "approved",
                                                        selectedNotification.notification_id
                                                    )
                                                }
                                                className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-emerald-700 active:scale-95"
                                            >
                                                ✓ Approve Pass
                                            </button>
                                            <button
                                                type="button"
                                                onClick={() =>
                                                    reviewRequest(
                                                        selectedRequest.update_request_id,
                                                        "rejected",
                                                        selectedNotification.notification_id
                                                    )
                                                }
                                                className="inline-flex items-center gap-1.5 rounded-lg bg-rose-600 px-4 py-2 text-xs font-semibold text-white shadow-sm transition hover:bg-rose-700 active:scale-95"
                                            >
                                                ✕ Disapprove
                                            </button>
                                        </>
                                    )}

                                    <button
                                        type="button"
                                        onClick={() => setSelectedNotification(null)}
                                        className="rounded-lg border border-zinc-200 bg-white px-4 py-2 text-xs font-semibold text-zinc-700 transition hover:bg-zinc-100 active:scale-95 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 dark:hover:bg-zinc-700"
                                    >
                                        Close
                                    </button>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>,
                document.body
            )}
        </div>
    );
};

export default NotificationsPage;
