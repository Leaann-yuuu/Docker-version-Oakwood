import { lazy, Suspense } from "react";
import { Route, Routes } from "react-router-dom";
import AppLayout from "../layout/AppLayout";
import ResidentLayout from "../layout/ResidentLayout";
import PortalSkeleton from "../components/Skeleton/PortalSkeleton";
import { AuthProvider } from "../contexts/AuthContext";
import ProtectedRoute from "./ProtectedRoute";
import RoleProtectedRoute from "./RoleProtectedRoute";

const LoginPage = lazy(() => import("../pages/Auth/LoginPage"));
const RegisterPage = lazy(() => import("../pages/Auth/RegisterPage"));
const ResidentLoginPage = lazy(() => import("../pages/Resident/Auth/ResidentLoginPage"));
const ResidentRegisterPage = lazy(() => import("../pages/Resident/Auth/ResidentRegisterPage"));

const DashboardPage = lazy(() => import("../pages/Dashboard/DashboardPage"));
const ResidentsPage = lazy(() => import("../pages/Residents/ResidentsPage"));
const GateLogsPage = lazy(() => import("../pages/GateLogs/GateLogsPage"));
const ActivityLogsPage = lazy(() => import("../pages/ActivityLogs/ActivityLogsPage"));
const ReportsPage = lazy(() => import("../pages/Reports/ReportsPage"));
const NotificationsPage = lazy(() => import("../pages/Notifications/NotificationsPage"));
const UpdateRequestsPage = lazy(() => import("../pages/UpdateRequests/UpdateRequestsPage"));
const VisitorManagementPage = lazy(() => import("../pages/Visitors/VisitorManagementPage"));

const ResidentHomePage = lazy(() => import("../pages/Resident/ResidentHomePage"));
const ResidentProfilePage = lazy(() => import("../pages/Resident/ResidentProfilePage"));
const ResidentLogsPage = lazy(() => import("../pages/Resident/ResidentLogsPage"));
const ResidentNotificationsPage = lazy(() => import("../pages/Resident/ResidentNotificationsPage"));
const ResidentUpdatesPage = lazy(() => import("../pages/Resident/ResidentUpdatesPage"));
const ResidentVisitorsPage = lazy(() => import("../pages/Resident/ResidentVisitorsPage"));
const ResidentHelpPage = lazy(() => import("../pages/Resident/ResidentHelpPage"));

const AppRoutes = () => {
    return (
        <AuthProvider>
            <Suspense fallback={<PortalSkeleton />}>
                <Routes>
                    <Route path="/" element={<LoginPage />} />
                    <Route path="/login" element={<LoginPage />} />
                    <Route path="/admin/login" element={<LoginPage />} />
                    <Route path="/guard/login" element={<LoginPage />} />
                    <Route path="/register" element={<RegisterPage />} />
                    <Route path="/resident/login" element={<ResidentLoginPage />} />
                    <Route path="/resident/register" element={<ResidentRegisterPage />} />

                    <Route
                        element={
                            <ProtectedRoute>
                                <RoleProtectedRoute role="admin">
                                    <AppLayout />
                                </RoleProtectedRoute>
                            </ProtectedRoute>
                        }
                    >
                        <Route path="/dashboard" element={<DashboardPage />} />
                        <Route path="/visitors" element={<VisitorManagementPage />} />
                        <Route path="/residents" element={<ResidentsPage />} />
                        <Route path="/gate-logs" element={<GateLogsPage />} />
                        <Route path="/activity-logs" element={<ActivityLogsPage />} />
                        <Route path="/reports" element={<ReportsPage />} />
                        <Route path="/notifications" element={<NotificationsPage />} />
                        <Route path="/update-requests" element={<UpdateRequestsPage />} />
                    </Route>

                    <Route
                        element={
                            <ProtectedRoute>
                                <RoleProtectedRoute role="resident">
                                    <ResidentLayout />
                                </RoleProtectedRoute>
                            </ProtectedRoute>
                        }
                    >
                        <Route path="/resident/home" element={<ResidentHomePage />} />
                        <Route path="/resident/visitors" element={<ResidentVisitorsPage />} />
                        <Route path="/resident/profile" element={<ResidentProfilePage />} />
                        <Route path="/resident/logs" element={<ResidentLogsPage />} />
                        <Route path="/resident/notifications" element={<ResidentNotificationsPage />} />
                        <Route path="/resident/updates" element={<ResidentUpdatesPage />} />
                        <Route path="/resident/help" element={<ResidentHelpPage />} />
                    </Route>
                </Routes>
            </Suspense>
        </AuthProvider>
    );
};

export default AppRoutes;
