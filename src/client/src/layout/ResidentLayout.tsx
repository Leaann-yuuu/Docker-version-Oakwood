import { useMemo } from "react";
import PortalLayout from "./PortalLayout";
import { residentNavItems } from "./navConfig";
import { useRealtimeEvents } from "../hooks/useRealtimeEvents";

const ResidentLayout = () => {
    const { unreadCount } = useRealtimeEvents();

    const navItemsWithBadges = useMemo(() => {
        return residentNavItems.map((item) => {
            if (item.label === "Notifications") {
                return { ...item, badgeCount: unreadCount };
            }
            return item;
        });
    }, [unreadCount]);

    return (
        <PortalLayout
            navItems={navItemsWithBadges}
            homePath="/resident/home"
            portalLabel="Resident Portal"
        />
    );
};

export default ResidentLayout;
