export type CameraHealthStatus = "online" | "offline";

interface StatusBadgeProps {
  status: CameraHealthStatus;
}

export const StatusBadge = ({ status }: StatusBadgeProps) => {
  const isOnline = status === "online";

  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-[11px] font-semibold capitalize ${
        isOnline
          ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-500/30"
          : "bg-rose-50 dark:bg-rose-500/15 text-rose-700 dark:text-rose-300 border border-rose-200 dark:border-rose-500/30"
      }`}
    >
      <span
        className={`h-1.5 w-1.5 rounded-full ${isOnline ? "bg-emerald-500 shadow-[0_0_6px_rgba(16,185,129,0.7)]" : "bg-rose-500 shadow-[0_0_6px_rgba(244,63,94,0.7)]"}`}
        aria-hidden
      />
      {status}
    </span>
  );
};

export default StatusBadge;
