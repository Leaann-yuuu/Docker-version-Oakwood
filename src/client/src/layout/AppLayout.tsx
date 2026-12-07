import { useMemo } from "react";
import PortalLayout from "./PortalLayout";
import { adminNavItems } from "./navConfig";
import { useAuth } from "../contexts/AuthContext";
import { useRealtimeEvents } from "../hooks/useRealtimeEvents";

const AppLayout = () => {
    const { unreadCount } = useRealtimeEvents();
    const { user } = useAuth();

    const navItemsWithBadges = useMemo(() => {
        let items = adminNavItems;
        const role = user?.user?.role as string | undefined;

        if (role === "guard" || role === "security_guard") {
            items = items.filter(
                (item) => !["Residents", "Reports"].includes(item.label)
            );
        }

        return items.map((item) => {
            if (item.label === "Notifications") {
                return { ...item, badgeCount: unreadCount };
            }
            return item;
        });
    }, [unreadCount, user]);

    return (
        <PortalLayout
            navItems={navItemsWithBadges}
            homePath="/dashboard"
            portalLabel="Oakwood Portal"
        />
    );
};

export default AppLayout;
