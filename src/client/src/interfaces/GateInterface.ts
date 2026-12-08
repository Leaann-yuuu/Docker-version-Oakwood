export interface GateUser {
    user_id: number;
    role: 'admin' | 'security_guard' | 'guard' | 'resident';
    first_name: string;
    middle_name?: string;
    last_name: string;
    suffix_name?: string;
    gender?: { gender_id: number; gender: string };
    birth_date?: string;
    age?: number | string;
    username?: string;
    email?: string;
    contact_number?: string;
    address?: string;
    plate_number?: string;
    car_model?: string;
    car_color?: string;
    profile_picture?: string | null;
    is_approved?: boolean | number;
    vehicles?: Array<{
        vehicle_id?: number;
        plate_number: string;
        car_model: string;
        car_color: string;
        is_primary?: boolean;
        or_cr_image?: string | null;
        license_image?: string | null;
        status?: string | null;
    }>;
}

export interface GateLog {
    gate_log_id: number;
    user_id?: number;
    plate_number: string;
    owner_name?: string;
    car_model?: string;
    car_color?: string;
    direction: 'IN' | 'OUT';
    status: 'authorized' | 'unauthorized';
    capture_image?: string | null;
    logged_at: string;
}

export interface VerifyPlateResponse {
    authorized: boolean;
    gate_status: 'open' | 'closed';
    direction: 'IN' | 'OUT';
    gate_action: string;
    gate_command: string;
    resident_username?: string;
    resident_name?: string;
    log: GateLog;
}

export interface CheckPlateResponse {
    registered: boolean;
    plate_number: string;
    resident_name?: string | null;
    car_model?: string | null;
    car_color?: string | null;
}

export interface DashboardOverview {
    gate_status: 'open' | 'closed';
    camera_status: 'online' | 'offline';
    entrance_camera_status: 'online' | 'offline';
    exit_camera_status: 'online' | 'offline';
    sensor_status: 'online' | 'offline';
    camera_stream_url?: string;
    entrance_camera_stream_url?: string;
    exit_camera_stream_url?: string;
    stats: {
        authorized_entries: number;
        authorized_exits: number;
        unauthorized_attempts: number;
        total_residents: number;
        pending_update_requests: number;
        unread_notifications: number;
    };
    recent_logs: GateLog[];
    entrance_active_plate?: {
        plate_number: string;
        status: 'idle' | 'scanning' | 'detected' | 'verifying' | 'verified' | 'error';
        authorized: boolean;
        resident_name?: string | null;
        car_model?: string | null;
        car_color?: string | null;
    } | null;
    exit_active_plate?: {
        plate_number: string;
        status: 'idle' | 'scanning' | 'detected' | 'verifying' | 'verified' | 'error';
        authorized: boolean;
        resident_name?: string | null;
        car_model?: string | null;
        car_color?: string | null;
    } | null;
    car_monitor?: {
        daily?: { count: number; entries: number; exits: number; trend: 'up' | 'down'; diff: number };
        weekly?: { count: number; entries: number; exits: number; trend: 'up' | 'down'; diff: number };
        monthly?: { count: number; entries: number; exits: number; trend: 'up' | 'down'; diff: number };
        yearly?: { count: number; entries: number; exits: number; trend: 'up' | 'down'; diff: number };
    };
}

export interface TrafficChart {
    period: string;
    labels: string[];
    authorized: number[];
    unauthorized: number[];
}

export interface NotificationItem {
    notification_id: number;
    user_id?: number;
    title: string;
    message: string;
    type: string;
    is_read: boolean;
    created_at: string;
}

export interface UpdateRequestItem {
    update_request_id: number;
    user_id: number;
    requested_changes: Record<string, string>;
    status: 'pending' | 'approved' | 'rejected';
    admin_notes?: string;
    resident?: GateUser;
    created_at: string;
}

export interface AnnouncementItem {
    announcement_id: number;
    user_id?: number | null;
    title: string;
    message: string;
    priority: 'info' | 'warning' | 'urgent';
    is_active: boolean;
    expires_at?: string | null;
    created_at: string;
    author?: {
        user_id: number;
        first_name: string;
        last_name: string;
        username?: string;
    } | null;
}

export interface ResidentRow extends GateUser {
    gender_id?: number;
}
