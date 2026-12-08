import { useCallback, useEffect, useState, type FormEvent, type ReactNode } from "react";
import { createPortal } from "react-dom";
import GateAccessService from "../../services/GateAccessService";
import type { ResidentRow } from "../../interfaces/GateInterface";
import Spinner from "../../components/Spinner/Spinner";
import { resolveDocumentUrl } from "../../config/endpoints";
import { useAuth } from "../../contexts/AuthContext";
import ResidentFormModal from "./ResidentFormModal";

const ResidentsSkeleton = () => (
    <div className="animate-pulse space-y-4">
        <div className="overflow-x-auto rounded-lg border border-zinc-200 dark:border-zinc-700">
            <table className="w-full divide-y divide-zinc-200 text-sm dark:divide-zinc-700">
                <thead className="bg-zinc-50 dark:bg-zinc-900">
                    <tr>
                        <Head>Name</Head>
                        <Head>Plate Number</Head>
                        <Head>Contact</Head>
                        <Head>Address</Head>
                        <Head>Actions</Head>
                    </tr>
                </thead>
                <tbody className="divide-y divide-zinc-200 bg-white dark:divide-zinc-700 dark:bg-zinc-800">
                    {[1, 2, 3, 4, 5].map((i) => (
                        <tr key={i}>
                            <td className="px-6 py-4"><div className="h-4 w-28 rounded bg-zinc-200 dark:bg-zinc-700" /></td>
                            <td className="px-6 py-4"><div className="h-4 w-20 rounded bg-zinc-200 dark:bg-zinc-700" /></td>
                            <td className="px-6 py-4"><div className="h-4 w-24 rounded bg-zinc-200 dark:bg-zinc-700" /></td>
                            <td className="px-6 py-4"><div className="h-4 w-36 rounded bg-zinc-200 dark:bg-zinc-700" /></td>
                            <td className="px-6 py-4">
                                <div className="h-6 w-16 rounded bg-zinc-200 dark:bg-zinc-700" />
                            </td>
                        </tr>
                    ))}
                </tbody>
            </table>
        </div>
    </div>
);

const ResidentsPage = () => {
    const { isAdmin } = useAuth();

    const [residents, setResidents] = useState<ResidentRow[]>([]);
    const [search, setSearch] = useState("");
    const [loading, setLoading] = useState(true);
    const [selectedResident, setSelectedResident] = useState<ResidentRow | null>(null);
    const [editingResident, setEditingResident] = useState<ResidentRow | null>(null);
    const [showAddModal, setShowAddModal] = useState(false);
    const [deletingResident, setDeletingResident] = useState<ResidentRow | null>(null);
    const [isDeleting, setIsDeleting] = useState(false);
    const [banner, setBanner] = useState<{ type: "success" | "error"; text: string } | null>(null);

    const [page, setPage] = useState(1);
    const [hasMore, setHasMore] = useState(true);
    const [loadingMore, setLoadingMore] = useState(false);

    const showBanner = useCallback((type: "success" | "error", text: string) => {
        setBanner({ type, text });
        window.setTimeout(() => setBanner((prev) => (prev?.text === text ? null : prev)), 5000);
    }, []);

    const syncResidentInList = useCallback((updated: ResidentRow) => {
        setResidents((prev) => {
            const exists = prev.some((r) => r.user_id === updated.user_id);
            if (!exists) return [updated, ...prev];
            return prev.map((r) => (r.user_id === updated.user_id ? updated : r));
        });
        setSelectedResident((prev) => (prev?.user_id === updated.user_id ? updated : prev));
    }, []);

    const handleConfirmDelete = async () => {
        if (!deletingResident) return;
        setIsDeleting(true);
        try {
            const res = await GateAccessService.destroyResident(deletingResident.user_id);
            setResidents((prev) => prev.filter((r) => r.user_id !== deletingResident.user_id));
            if (selectedResident?.user_id === deletingResident.user_id) {
                setSelectedResident(null);
            }
            showBanner("success", res.data?.message || "Resident deleted.");
            setDeletingResident(null);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            showBanner("error", axiosErr.response?.data?.message || "Failed to delete resident.");
        } finally {
            setIsDeleting(false);
        }
    };

    const handleToggleResidentStatus = async (resident: ResidentRow) => {
        const currentlyActive = resident.is_approved === undefined ? true : Boolean(resident.is_approved);
        const actionLabel = currentlyActive ? "Suspend" : "Reactivate";
        if (!window.confirm(`${actionLabel} ${fullName(resident)}'s account? ${currentlyActive ? "This will pause their mobile app login and automated gate access." : "This will restore their login and gate access."}`)) {
            return;
        }
        try {
            const res = await GateAccessService.toggleResidentStatus(resident.user_id, !currentlyActive);
            if (res.data?.resident) {
                syncResidentInList(res.data.resident);
            }
            showBanner("success", res.data?.message || `Resident ${actionLabel.toLowerCase()}d.`);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            showBanner("error", axiosErr.response?.data?.message || `Failed to ${actionLabel.toLowerCase()} resident.`);
        }
    };

    const loadResidents = useCallback((pageNum: number, query: string, append = false) => {
        if (pageNum === 1) {
            setLoading(true);
        } else {
            setLoadingMore(true);
        }

        GateAccessService.loadResidents(pageNum, query)
            .then((res) => {
                const fetchedData = res.data.residents.data ?? [];
                const lastPage = res.data.residents.last_page ?? 1;

                if (append) {
                    setResidents((prev) => [...prev, ...fetchedData]);
                } else {
                    setResidents(fetchedData);
                }

                setHasMore(pageNum < lastPage);
                setPage(pageNum);
            })
            .finally(() => {
                setLoading(false);
                setLoadingMore(false);
            });
    }, []);

    useEffect(() => {
        loadResidents(1, "");
    }, [loadResidents]);

    useEffect(() => {
        const handle = window.setTimeout(() => {
            loadResidents(1, search);
        }, 250);

        return () => window.clearTimeout(handle);
    }, [loadResidents, search]);

    const loadNextPage = () => {
        if (loading || loadingMore || !hasMore) return;
        loadResidents(page + 1, search, true);
    };

    const handleScroll = (e: React.UIEvent<HTMLDivElement>) => {
        const target = e.currentTarget;
        const isNearBottom = target.scrollHeight - target.scrollTop <= target.clientHeight + 10;
        if (isNearBottom && hasMore && !loadingMore && !loading) {
            loadNextPage();
        }
    };

    return (
        <div className="space-y-6">
            <div className="flex flex-wrap items-center justify-between gap-4">
                <div>
                    <h2 className="text-2xl font-bold text-zinc-900 dark:text-zinc-100">Residents Management</h2>
                    <p className="text-sm text-zinc-600 dark:text-zinc-400">
                        {isAdmin
                            ? "Manage resident profiles, vehicles, OR/CR verifications, and passwords"
                            : "View resident profiles and registered vehicle information"}
                    </p>
                </div>
                {isAdmin && (
                    <button
                        type="button"
                        onClick={() => setShowAddModal(true)}
                        className="inline-flex items-center gap-2 rounded-lg bg-emerald-600 px-4 py-2.5 text-sm font-semibold text-white shadow-xs hover:bg-emerald-500 transition cursor-pointer"
                    >
                        <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={2.2}>
                            <path strokeLinecap="round" strokeLinejoin="round" d="M12 4v16m8-8H4" />
                        </svg>
                        Add Resident
                    </button>
                )}
            </div>

            {banner && (
                <div
                    className={`flex items-center justify-between rounded-xl border px-4 py-3 text-sm font-medium ${banner.type === "success"
                        ? "border-emerald-500/30 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300"
                        : "border-red-500/30 bg-red-500/10 text-red-700 dark:text-red-300"
                        }`}
                >
                    <span>{banner.text}</span>
                    <button
                        type="button"
                        onClick={() => setBanner(null)}
                        className="ml-4 text-xs opacity-70 hover:opacity-100 cursor-pointer"
                    >
                        Dismiss
                    </button>
                </div>
            )}

            <div className="space-y-4">
                <input
                    value={search}
                    onChange={(event) => setSearch(event.target.value)}
                    placeholder="Search by name, plate number, or contact..."
                    className="w-full rounded-lg border border-zinc-300 bg-white px-4 py-3 text-sm text-zinc-900 transition focus:border-transparent focus:ring-2 focus:ring-zinc-500 dark:border-zinc-600 dark:bg-zinc-800 dark:text-zinc-100"
                />

                {loading ? <ResidentsSkeleton /> : (
                    <div className="space-y-4">
                        <div
                            onScroll={handleScroll}
                            className="max-h-[420px] overflow-y-auto rounded-lg border border-zinc-200 dark:border-zinc-700 bg-white dark:bg-zinc-800"
                        >
                            <table className="w-full divide-y divide-zinc-200 text-sm dark:divide-zinc-700 relative">
                                <thead className="bg-zinc-50 dark:bg-zinc-900 sticky top-0 z-10">
                                    <tr>
                                        <Head>Name</Head>
                                        <Head>Plate Number</Head>
                                        <Head>Contact</Head>
                                        <Head>Address</Head>
                                        <Head>Actions</Head>
                                    </tr>
                                </thead>
                                <tbody className="divide-y divide-zinc-200 bg-white dark:divide-zinc-700 dark:bg-zinc-800">
                                    {residents.length > 0 ? residents.map((resident) => {
                                        const vehicleCount = resident.vehicles?.length ?? (resident.plate_number ? 1 : 0);
                                        const pendingVehicles = (resident.vehicles ?? []).filter((v) => v.status === "pending").length;
                                        const isActive = resident.is_approved === undefined ? true : Boolean(resident.is_approved);
                                        return (
                                            <tr key={resident.user_id} className="hover:bg-zinc-50 dark:hover:bg-zinc-700/50">
                                                <td className="whitespace-nowrap px-6 py-4 font-medium text-zinc-900 dark:text-zinc-100">
                                                    <div className="flex items-center gap-2">
                                                        <span>{fullName(resident)}</span>
                                                        <span className={`rounded-full px-2 py-0.5 text-[10px] font-bold border ${isActive
                                                            ? "bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/25"
                                                            : "bg-red-500/15 text-red-600 dark:text-red-400 border-red-500/30"
                                                            }`}>
                                                            {isActive ? "Active" : "Suspended"}
                                                        </span>
                                                        {pendingVehicles > 0 && (
                                                            <span className="rounded-full bg-amber-500/15 px-2 py-0.5 text-[10px] font-bold text-amber-600 dark:text-amber-400 border border-amber-500/30">
                                                                {pendingVehicles} Pending OR/CR
                                                            </span>
                                                        )}
                                                    </div>
                                                </td>
                                                <td className="whitespace-nowrap px-6 py-4 font-mono text-zinc-900 dark:text-zinc-100">
                                                    <div className="flex items-center gap-1.5">
                                                        <span>{resident.plate_number || (vehicleCount > 0 ? resident.vehicles?.[0]?.plate_number : "No vehicle")}</span>
                                                        {vehicleCount > 1 && (
                                                            <span className="rounded bg-zinc-200 px-1.5 py-0.5 text-[10px] font-sans font-semibold text-zinc-700 dark:bg-zinc-700 dark:text-zinc-200">
                                                                +{vehicleCount - 1}
                                                            </span>
                                                        )}
                                                    </div>
                                                </td>
                                                <td className="whitespace-nowrap px-6 py-4 text-zinc-900 dark:text-zinc-100">{resident.contact_number || "-"}</td>
                                                <td className="px-6 py-4 text-zinc-900 dark:text-zinc-100">{limitText(resident.address || "-", 35)}</td>
                                                <td className="whitespace-nowrap px-6 py-4">
                                                    <div className="flex items-center gap-2">
                                                        <button
                                                            type="button"
                                                            onClick={() => setSelectedResident(resident)}
                                                            className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-200 bg-white px-3 py-1.5 text-xs font-semibold text-zinc-700 shadow-xs hover:bg-zinc-50 hover:text-zinc-900 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 dark:hover:bg-zinc-700 transition cursor-pointer"
                                                        >
                                                            <svg className="h-3.5 w-3.5 text-zinc-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                                                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z" />
                                                            </svg>
                                                            Details
                                                        </button>
                                                        {isAdmin && (
                                                            <>
                                                                <button
                                                                    type="button"
                                                                    onClick={() => handleToggleResidentStatus(resident)}
                                                                    className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition cursor-pointer ${isActive
                                                                        ? "border-amber-500/30 bg-amber-500/10 text-amber-700 hover:bg-amber-500/20 dark:text-amber-300"
                                                                        : "border-emerald-500/30 bg-emerald-500/10 text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300"
                                                                        }`}
                                                                >
                                                                    {isActive ? "Suspend" : "Reactivate"}
                                                                </button>
                                                                <button
                                                                    type="button"
                                                                    onClick={() => setEditingResident(resident)}
                                                                    className="inline-flex items-center gap-1 rounded-lg border border-emerald-500/30 bg-emerald-500/10 px-2.5 py-1.5 text-xs font-semibold text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300 transition cursor-pointer"
                                                                >
                                                                    Edit
                                                                </button>
                                                                <button
                                                                    type="button"
                                                                    onClick={() => setDeletingResident(resident)}
                                                                    className="inline-flex items-center gap-1 rounded-lg border border-red-500/30 bg-red-500/10 px-2.5 py-1.5 text-xs font-semibold text-red-600 hover:bg-red-500/20 dark:text-red-400 transition cursor-pointer"
                                                                >
                                                                    Delete
                                                                </button>
                                                            </>
                                                        )}
                                                    </div>
                                                </td>
                                            </tr>
                                        );
                                    }) : (
                                        <tr>
                                            <td colSpan={5} className="px-6 py-8 text-center text-zinc-500">No residents found</td>
                                        </tr>
                                    )}
                                </tbody>
                            </table>
                        </div>

                        {hasMore && (
                            <div className="flex justify-center pt-2">
                                <button
                                    type="button"
                                    onClick={loadNextPage}
                                    disabled={loadingMore}
                                    className="px-4 py-2 text-xs font-semibold text-zinc-500 hover:text-zinc-800 dark:text-zinc-400 dark:hover:text-zinc-200 transition-colors disabled:opacity-50 cursor-pointer"
                                >
                                    {loadingMore ? (
                                        <div className="flex items-center gap-2">
                                            <Spinner size="sm" />
                                            <span>Loading more residents...</span>
                                        </div>
                                    ) : (
                                        "Scroll down or click here to load more"
                                    )}
                                </button>
                            </div>
                        )}
                    </div>
                )}
            </div>

            {selectedResident && (
                <ResidentDetailsModal
                    resident={selectedResident}
                    isAdmin={isAdmin}
                    onClose={() => setSelectedResident(null)}
                    onEdit={() => setEditingResident(selectedResident)}
                    onResidentUpdated={(updated, msg) => {
                        syncResidentInList(updated);
                        if (msg) showBanner("success", msg);
                    }}
                    onError={(msg) => showBanner("error", msg)}
                />
            )}

            {(showAddModal || editingResident) && (
                <ResidentFormModal
                    resident={editingResident}
                    onClose={() => {
                        setShowAddModal(false);
                        setEditingResident(null);
                    }}
                    onSaved={(saved, msg) => {
                        syncResidentInList(saved);
                        showBanner("success", msg);
                        setShowAddModal(false);
                        setEditingResident(null);
                    }}
                />
            )}

            {deletingResident && createPortal(
                <div className="fixed inset-0 z-[100002] flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm">
                    <div className="w-full max-w-md rounded-2xl border border-zinc-200 bg-white p-6 shadow-2xl dark:border-zinc-800 dark:bg-[#18181b] text-zinc-900 dark:text-zinc-100 space-y-4">
                        <h3 className="text-lg font-bold">Delete Resident Account?</h3>
                        <p className="text-sm text-zinc-600 dark:text-zinc-400">
                            Are you sure you want to remove <span className="font-semibold text-zinc-900 dark:text-zinc-100">{fullName(deletingResident)}</span>? Their registered vehicles will no longer be authorized at the gate.
                        </p>
                        <div className="flex justify-end gap-3 pt-2">
                            <button
                                type="button"
                                onClick={() => setDeletingResident(null)}
                                disabled={isDeleting}
                                className="rounded-lg border border-zinc-300 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 cursor-pointer"
                            >
                                Cancel
                            </button>
                            <button
                                type="button"
                                onClick={handleConfirmDelete}
                                disabled={isDeleting}
                                className="inline-flex items-center gap-2 rounded-lg bg-red-600 px-4 py-2 text-sm font-semibold text-white hover:bg-red-500 disabled:opacity-50 cursor-pointer"
                            >
                                {isDeleting && <Spinner size="sm" />}
                                Yes, Delete
                            </button>
                        </div>
                    </div>
                </div>,
                document.body
            )}
        </div>
    );
};

const VEHICLE_TYPES = ["Sedan", "SUV", "Pickup", "Van", "Hatchback", "MPV", "Motorcycle", "Other"];

const ResidentDetailsModal = ({
    resident,
    isAdmin,
    onClose,
    onEdit,
    onResidentUpdated,
    onError,
}: {
    resident: ResidentRow;
    isAdmin: boolean;
    onClose: () => void;
    onEdit: () => void;
    onResidentUpdated: (updated: ResidentRow, msg?: string) => void;
    onError: (msg: string) => void;
}) => {
    const [showAddVehicle, setShowAddVehicle] = useState(false);
    const [newPlate, setNewPlate] = useState("");
    const [newModel, setNewModel] = useState("Sedan");
    const [newColor, setNewColor] = useState("");
    const [newPrimary, setNewPrimary] = useState(false);
    const [newOrCrFile, setNewOrCrFile] = useState<File | null>(null);
    const [vehicleBusy, setVehicleBusy] = useState(false);
    const [vehicleError, setVehicleError] = useState<string | null>(null);

    const handleAddVehicle = async (e: FormEvent) => {
        e.preventDefault();
        setVehicleError(null);
        if (!newPlate.trim() || !newColor.trim()) {
            setVehicleError("Plate number and color are required.");
            return;
        }
        setVehicleBusy(true);
        try {
            const fd = new FormData();
            fd.append("plate_number", newPlate.trim().toUpperCase());
            fd.append("car_model", newModel);
            fd.append("car_color", newColor.trim());
            fd.append("is_primary", newPrimary ? "1" : "0");
            if (newOrCrFile) {
                fd.append("or_cr_image", newOrCrFile);
            }
            const res = await GateAccessService.adminAddVehicle(resident.user_id, fd);
            onResidentUpdated(res.data.resident, res.data.message);
            setNewPlate("");
            setNewColor("");
            setNewPrimary(false);
            setNewOrCrFile(null);
            setShowAddVehicle(false);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            setVehicleError(axiosErr.response?.data?.message || "Failed to add vehicle.");
        } finally {
            setVehicleBusy(false);
        }
    };

    const handleVehicleStatus = async (vehicleId: number, status: "approved" | "rejected" | "suspended") => {
        setVehicleBusy(true);
        try {
            const res = await GateAccessService.adminUpdateVehicleStatus(resident.user_id, vehicleId, status);
            onResidentUpdated(res.data.resident, res.data.message);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            onError(axiosErr.response?.data?.message || "Failed to update vehicle status.");
        } finally {
            setVehicleBusy(false);
        }
    };

    const handleSetPrimary = async (vehicleId: number) => {
        setVehicleBusy(true);
        try {
            const res = await GateAccessService.adminSetPrimaryVehicle(resident.user_id, vehicleId);
            onResidentUpdated(res.data.resident, res.data.message);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            onError(axiosErr.response?.data?.message || "Failed to set primary vehicle.");
        } finally {
            setVehicleBusy(false);
        }
    };

    const handleDeleteVehicle = async (vehicleId: number, plate: string) => {
        if (!window.confirm(`Remove vehicle ${plate} from ${fullName(resident)}?`)) return;
        setVehicleBusy(true);
        try {
            const res = await GateAccessService.adminDeleteVehicle(resident.user_id, vehicleId);
            onResidentUpdated(res.data.resident, res.data.message);
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string } } };
            onError(axiosErr.response?.data?.message || "Failed to remove vehicle.");
        } finally {
            setVehicleBusy(false);
        }
    };
    const [previewDoc, setPreviewDoc] = useState<{
        residentName: string;
        activeTab: "or_cr" | "valid_id" | "both";
        orCrUrl: string | null;
        validIdUrl: string | null;
        vehicleType?: string | null;
        plateNumber?: string | null;
    } | null>(null);
    const [fullImage, setFullImage] = useState<{
        url: string;
        title: string;
        docType: string;
    } | null>(null);

    useEffect(() => {
        const handleKeyDown = (e: KeyboardEvent) => {
            if (e.key === "Escape") {
                if (fullImage) {
                    setFullImage(null);
                } else if (previewDoc) {
                    setPreviewDoc(null);
                }
            }
        };
        window.addEventListener("keydown", handleKeyDown);
        return () => window.removeEventListener("keydown", handleKeyDown);
    }, [fullImage, previewDoc]);

    const vehiclesList = (resident.vehicles && resident.vehicles.length > 0)
        ? resident.vehicles
        : (resident.plate_number ? [{
            plate_number: resident.plate_number,
            car_model: resident.car_model || "N/A",
            car_color: resident.car_color || "N/A",
            is_primary: true,
            or_cr_image: null,
            license_image: null,
        }] : []);

    const primaryVeh = vehiclesList.find((v) => v.is_primary) || vehiclesList[0];
    const primaryOrCrUrl = resolveDocumentUrl(primaryVeh?.or_cr_image);
    const primaryValidIdUrl = resolveDocumentUrl(primaryVeh?.license_image);

    const openResidentDocs = (
        tab: "or_cr" | "valid_id" | "both",
        veh?: (typeof vehiclesList)[number]
    ) => {
        const target = veh || primaryVeh;
        setPreviewDoc({
            residentName: fullName(resident),
            activeTab: tab,
            orCrUrl: resolveDocumentUrl(target?.or_cr_image),
            validIdUrl: resolveDocumentUrl(target?.license_image),
            vehicleType: target?.car_model || resident.car_model,
            plateNumber: target?.plate_number || resident.plate_number,
        });
    };

    return createPortal(
        <div className="fixed inset-0 z-[100000] overflow-y-auto">
            <div className="flex min-h-screen items-center justify-center p-4 sm:p-6 text-left">
                {/* Backdrop */}
                <button
                    type="button"
                    aria-label="Close modal"
                    onClick={onClose}
                    className="fixed inset-0 bg-black/75 backdrop-blur-md transition-opacity cursor-pointer"
                />

                {/* Modal card */}
                <div className="relative w-full max-w-2xl overflow-hidden rounded-2xl border border-zinc-200 bg-white shadow-2xl dark:border-zinc-800 dark:bg-[#18181b] text-zinc-900 dark:text-zinc-100 z-10 animate-in fade-in zoom-in-95 duration-150">
                    {/* Header */}
                    <div className="flex items-center justify-between border-b border-zinc-200 px-6 py-5 dark:border-zinc-800">
                        <div className="flex items-center gap-3">
                            <div className="flex h-11 w-11 items-center justify-center rounded-xl bg-emerald-500/10 text-emerald-600 dark:bg-emerald-500/20 dark:text-emerald-400">
                                <svg className="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z" />
                                </svg>
                            </div>
                            <div>
                                <h3 className="text-xl font-bold leading-tight">
                                    {fullName(resident)}
                                </h3>
                                <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                    Resident Profile • @{resident.username || "resident"}
                                </p>
                            </div>
                        </div>
                        <div className="flex items-center gap-2">
                            {isAdmin && (
                                <button
                                    type="button"
                                    onClick={onEdit}
                                    className="inline-flex items-center gap-1.5 rounded-lg border border-zinc-300 bg-white px-3 py-1.5 text-xs font-semibold text-zinc-700 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 dark:hover:bg-zinc-700 transition cursor-pointer"
                                >
                                    Edit Profile
                                </button>
                            )}
                            <button
                                type="button"
                                onClick={() => openResidentDocs("both")}
                                className="inline-flex items-center gap-1.5 rounded-lg border border-emerald-500/30 bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-500 transition cursor-pointer"
                            >
                                View OR/CR &amp; ID
                            </button>
                            <button
                                type="button"
                                onClick={onClose}
                                className="rounded-lg p-2 text-zinc-400 hover:bg-zinc-100 hover:text-zinc-600 dark:hover:bg-zinc-800 dark:hover:text-zinc-200 transition cursor-pointer"
                                aria-label="Close"
                            >
                                <svg className="h-5 w-5" viewBox="0 0 24 24" fill="none" stroke="currentColor">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M6 18L18 6M6 6l12 12" />
                                </svg>
                            </button>
                        </div>
                    </div>

                    {/* Content */}
                    <div className="max-h-[72vh] overflow-y-auto p-6 space-y-6">
                        {/* Personal Details Grid */}
                        <div>
                            <h4 className="mb-3 text-xs font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500">
                                Personal &amp; Verification Information
                            </h4>
                            <div className="grid gap-3 sm:grid-cols-2">
                                <InfoItem label="Email Address" value={resident.email || "N/A"} />
                                <InfoItem label="Contact Number" value={resident.contact_number || "N/A"} />
                                <InfoItem label="Gender" value={resident.gender?.gender || "N/A"} />
                                <InfoItem label="Birthdate" value={resident.birth_date || "N/A"} />
                                <InfoItem label="Age" value={resident.age ? String(resident.age) : "N/A"} />
                                <InfoItem label="Address" value={resident.address || "N/A"} />
                                <InfoItem label="Vehicle Type" value={primaryVeh?.car_model || resident.car_model || "Not provided"} />
                                <InfoItem label="Plate Number" value={primaryVeh?.plate_number || resident.plate_number || "Not provided"} />
                                <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/50 p-3.5 dark:border-zinc-800/80 dark:bg-zinc-900/40 sm:col-span-2">
                                    <p className="text-[11px] font-semibold uppercase tracking-wider text-zinc-400 dark:text-zinc-500">Valid ID & OR/CR (Resident & Vehicle Verification)</p>
                                    <div className="mt-1.5 flex items-center gap-2">
                                        <button
                                            type="button"
                                            onClick={() => openResidentDocs("both")}
                                            className="inline-flex items-center gap-1.5 rounded-md border border-emerald-500/30 bg-emerald-500/15 px-2.5 py-1 text-xs font-semibold text-emerald-700 dark:text-emerald-300 hover:bg-emerald-500/25 transition cursor-pointer"
                                        >
                                            <svg className="h-3.5 w-3.5" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={2}>
                                                <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                                                <path strokeLinecap="round" strokeLinejoin="round" d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z" />
                                            </svg>
                                            View Valid ID & OR/CR
                                        </button>
                                        <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${primaryOrCrUrl || primaryValidIdUrl ? "bg-emerald-500/15 text-emerald-600 dark:text-emerald-400" : "bg-amber-500/15 text-amber-600 dark:text-amber-400"}`}>
                                            {primaryOrCrUrl || primaryValidIdUrl ? "Uploaded" : "No file"}
                                        </span>
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Registered Vehicles / Car Info */}
                        <div>
                            <div className="mb-3 flex items-center justify-between gap-2">
                                <h4 className="text-xs font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 flex items-center gap-2">
                                    <svg className="h-4 w-4 text-amber-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M8 17a2 2 0 100 4 2 2 0 000-4zm10 0a2 2 0 100 4 2 2 0 000-4zM5 11l1.5-4.5A2 2 0 018.4 5h7.2a2 2 0 011.9 1.5L19 11M5 11h14M5 11v6h14v-6" />
                                    </svg>
                                    Registered Vehicles ({vehiclesList.length})
                                </h4>
                                {isAdmin && (
                                    <button
                                        type="button"
                                        onClick={() => {
                                            setShowAddVehicle((v) => !v);
                                            setVehicleError(null);
                                        }}
                                        className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-500 transition cursor-pointer"
                                    >
                                        {showAddVehicle ? "Cancel" : "+ Add Vehicle"}
                                    </button>
                                )}
                            </div>

                            {isAdmin && showAddVehicle && (
                                <form
                                    onSubmit={handleAddVehicle}
                                    className="mb-4 rounded-xl border border-emerald-500/30 bg-emerald-500/5 p-4 space-y-3"
                                >
                                    <p className="text-xs font-bold text-emerald-700 dark:text-emerald-300">
                                        Add Vehicle for {fullName(resident)}
                                    </p>
                                    {vehicleError && (
                                        <p className="text-xs font-medium text-red-500">{vehicleError}</p>
                                    )}
                                    <div className="grid gap-3 sm:grid-cols-3">
                                        <input
                                            required
                                            value={newPlate}
                                            onChange={(e) => setNewPlate(e.target.value.toUpperCase())}
                                            placeholder="Plate (e.g. ABC 1234)"
                                            className="rounded-lg border border-zinc-300 bg-white px-3 py-2 font-mono text-xs uppercase text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                        />
                                        <select
                                            value={newModel}
                                            onChange={(e) => setNewModel(e.target.value)}
                                            className="rounded-lg border border-zinc-300 bg-white px-3 py-2 text-xs text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                        >
                                            {VEHICLE_TYPES.map((t) => (
                                                <option key={t} value={t}>{t}</option>
                                            ))}
                                        </select>
                                        <input
                                            required
                                            value={newColor}
                                            onChange={(e) => setNewColor(e.target.value)}
                                            placeholder="Color (e.g. Silver)"
                                            className="rounded-lg border border-zinc-300 bg-white px-3 py-2 text-xs text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
                                        />
                                    </div>
                                    <div className="flex flex-wrap items-center justify-between gap-3">
                                        <div className="flex flex-wrap items-center gap-4">
                                            <label className="text-xs text-zinc-600 dark:text-zinc-400">
                                                <span className="mr-2 font-medium">OR/CR (optional):</span>
                                                <input
                                                    type="file"
                                                    accept="image/*"
                                                    onChange={(e) => setNewOrCrFile(e.target.files?.[0] ?? null)}
                                                    className="text-xs"
                                                />
                                            </label>
                                            <label className="inline-flex items-center gap-1.5 text-xs text-zinc-700 dark:text-zinc-300 cursor-pointer">
                                                <input
                                                    type="checkbox"
                                                    checked={newPrimary}
                                                    onChange={(e) => setNewPrimary(e.target.checked)}
                                                    className="accent-emerald-600"
                                                />
                                                Set as Primary
                                            </label>
                                        </div>
                                        <button
                                            type="submit"
                                            disabled={vehicleBusy}
                                            className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-1.5 text-xs font-semibold text-white hover:bg-emerald-500 disabled:opacity-50 cursor-pointer"
                                        >
                                            {vehicleBusy && <Spinner size="sm" />}
                                            Save Vehicle
                                        </button>
                                    </div>
                                </form>
                            )}

                            {vehiclesList.length > 0 ? (
                                <div className="space-y-2.5">
                                    {vehiclesList.map((vehicle, idx) => {
                                        const vStatus = (vehicle.status || "approved").toLowerCase();
                                        const statusStyle =
                                            vStatus === "pending"
                                                ? "bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30"
                                                : vStatus === "rejected" || vStatus === "suspended"
                                                    ? "bg-red-500/15 text-red-600 dark:text-red-400 border-red-500/30"
                                                    : "bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/20";
                                        const statusLabel =
                                            vStatus === "pending"
                                                ? "Pending OR/CR"
                                                : vStatus === "suspended"
                                                    ? "Suspended"
                                                    : vStatus === "rejected"
                                                        ? "Rejected"
                                                        : "Approved";

                                        return (
                                            <div
                                                key={vehicle.vehicle_id || idx}
                                                className="flex flex-col gap-3 rounded-xl border border-zinc-200 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-900/60"
                                            >
                                                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                                                    <div className="flex items-center gap-3">
                                                        <div className="rounded-lg bg-zinc-900 px-3 py-1.5 font-mono text-sm font-bold tracking-wider text-white shadow-xs dark:bg-zinc-800 dark:border dark:border-zinc-700">
                                                            {vehicle.plate_number}
                                                        </div>
                                                        <div>
                                                            <p className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">
                                                                {vehicle.car_model || "Vehicle Type Unspecified"}
                                                            </p>
                                                            <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                                                Color: {vehicle.car_color || "N/A"}
                                                            </p>
                                                        </div>
                                                    </div>
                                                    <div className="flex flex-wrap items-center gap-2">
                                                        <span className={`rounded-full px-2.5 py-0.5 text-[11px] font-semibold border ${statusStyle}`}>
                                                            {statusLabel}
                                                        </span>
                                                        {vehicle.is_primary && (
                                                            <span className="rounded-full bg-blue-500/15 px-2.5 py-0.5 text-[11px] font-semibold text-blue-600 dark:text-blue-400 border border-blue-500/20">
                                                                Primary
                                                            </span>
                                                        )}
                                                        <button
                                                            type="button"
                                                            onClick={() => openResidentDocs("both", vehicle)}
                                                            className="rounded-md border border-emerald-500/30 bg-emerald-500/15 px-2.5 py-1 text-xs font-semibold text-emerald-700 dark:text-emerald-300 hover:bg-emerald-500/25 transition cursor-pointer"
                                                        >
                                                            View OR/CR
                                                        </button>
                                                    </div>
                                                </div>

                                                {isAdmin && vehicle.vehicle_id && (
                                                    <div className="flex flex-wrap items-center justify-end gap-2 border-t border-zinc-200/80 pt-2.5 dark:border-zinc-800">
                                                        {vStatus !== "approved" && (
                                                            <button
                                                                type="button"
                                                                disabled={vehicleBusy}
                                                                onClick={() => handleVehicleStatus(vehicle.vehicle_id!, "approved")}
                                                                className="rounded-md bg-emerald-600 px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-emerald-500 disabled:opacity-50 cursor-pointer"
                                                            >
                                                                Approve Gate Access
                                                            </button>
                                                        )}
                                                        {vStatus === "pending" && (
                                                            <button
                                                                type="button"
                                                                disabled={vehicleBusy}
                                                                onClick={() => handleVehicleStatus(vehicle.vehicle_id!, "rejected")}
                                                                className="rounded-md border border-red-500/30 bg-red-500/10 px-2.5 py-1 text-[11px] font-semibold text-red-600 hover:bg-red-500/20 dark:text-red-400 disabled:opacity-50 cursor-pointer"
                                                            >
                                                                Reject
                                                            </button>
                                                        )}
                                                        {vStatus === "approved" && (
                                                            <button
                                                                type="button"
                                                                disabled={vehicleBusy}
                                                                onClick={() => handleVehicleStatus(vehicle.vehicle_id!, "suspended")}
                                                                className="rounded-md border border-amber-500/30 bg-amber-500/10 px-2.5 py-1 text-[11px] font-semibold text-amber-600 hover:bg-amber-500/20 dark:text-amber-400 disabled:opacity-50 cursor-pointer"
                                                            >
                                                                Suspend
                                                            </button>
                                                        )}
                                                        {!vehicle.is_primary && vStatus === "approved" && (
                                                            <button
                                                                type="button"
                                                                disabled={vehicleBusy}
                                                                onClick={() => handleSetPrimary(vehicle.vehicle_id!)}
                                                                className="rounded-md border border-zinc-300 bg-white px-2.5 py-1 text-[11px] font-semibold text-zinc-700 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 disabled:opacity-50 cursor-pointer"
                                                            >
                                                                Set Primary
                                                            </button>
                                                        )}
                                                        <button
                                                            type="button"
                                                            disabled={vehicleBusy}
                                                            onClick={() => handleDeleteVehicle(vehicle.vehicle_id!, vehicle.plate_number)}
                                                            className="rounded-md border border-red-500/30 px-2.5 py-1 text-[11px] font-semibold text-red-600 hover:bg-red-500/10 dark:text-red-400 disabled:opacity-50 cursor-pointer"
                                                        >
                                                            Remove
                                                        </button>
                                                    </div>
                                                )}
                                            </div>
                                        );
                                    })}
                                </div>
                            ) : (
                                <div className="rounded-xl border border-dashed border-zinc-200 p-6 text-center text-sm text-zinc-500 dark:border-zinc-800 dark:text-zinc-400">
                                    No registered vehicles found for this resident.
                                    {isAdmin && " Click '+ Add Vehicle' above to register one."}
                                </div>
                            )}
                        </div>
                    </div>

                    {/* Footer */}
                    <div className="flex justify-end border-t border-zinc-200 px-6 py-4 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-900/30">
                        <button
                            type="button"
                            onClick={onClose}
                            className="rounded-lg border border-zinc-300 bg-white px-5 py-2 text-sm font-semibold text-zinc-700 shadow-xs hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 dark:hover:bg-zinc-700 transition cursor-pointer"
                        >
                            Close
                        </button>
                    </div>
                </div>
            </div>

            {previewDoc && (
                <div
                    className="fixed inset-0 z-[100001] flex items-center justify-center bg-black/80 p-4 backdrop-blur-md"
                    onClick={() => setPreviewDoc(null)}
                >
                    <div
                        className="relative max-h-[92vh] w-full max-w-4xl overflow-hidden rounded-2xl border border-white/15 bg-zinc-900 p-5 shadow-2xl flex flex-col"
                        onClick={(e) => e.stopPropagation()}
                    >
                        <div className="mb-4 flex flex-wrap items-start justify-between gap-3 border-b border-white/10 pb-3">
                            <div>
                                <h3 className="text-base font-bold text-white">
                                    {previewDoc.residentName} — Valid ID & OR/CR Verification
                                </h3>
                                <p className="mt-0.5 text-xs text-zinc-400">
                                    Vehicle Type: <span className="font-semibold text-zinc-200">{previewDoc.vehicleType || "Not provided"}</span>
                                    {" • "}
                                    Plate Number: <span className="font-mono font-semibold text-emerald-400">{previewDoc.plateNumber || "Not provided"}</span>
                                </p>
                            </div>
                            <button
                                type="button"
                                onClick={() => setPreviewDoc(null)}
                                className="rounded-lg p-1.5 text-zinc-400 hover:bg-white/10 hover:text-white transition cursor-pointer"
                            >
                                <svg className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                                </svg>
                            </button>
                        </div>

                        <div className="grid grid-cols-1 gap-4 overflow-y-auto pr-1 md:grid-cols-2">
                            <div className="flex flex-col rounded-xl border border-white/10 bg-zinc-950/70 p-3">
                                <div className="mb-2.5 flex items-center justify-between">
                                    <div className="flex items-center gap-2">
                                        <span className="text-xs font-bold uppercase tracking-wider text-zinc-200">
                                            Valid ID (Resident Verification)
                                        </span>
                                        {previewDoc.validIdUrl ? (
                                            <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-[10px] font-semibold text-emerald-400">
                                                Uploaded
                                            </span>
                                        ) : (
                                            <span className="rounded-full bg-amber-500/20 px-2 py-0.5 text-[10px] font-semibold text-amber-400">
                                                Not Uploaded
                                            </span>
                                        )}
                                    </div>
                                    {previewDoc.validIdUrl && (
                                        <button
                                            type="button"
                                            onClick={() =>
                                                setFullImage({
                                                    url: previewDoc.validIdUrl!,
                                                    title: `${previewDoc.residentName} — Valid ID`,
                                                    docType: "Valid ID (Resident Verification)",
                                                })
                                            }
                                            className="rounded-md border border-white/15 bg-white/10 px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-white/20 transition cursor-pointer"
                                        >
                                            Open Full Image
                                        </button>
                                    )}
                                </div>
                                {previewDoc.validIdUrl ? (
                                    <div
                                        onClick={() =>
                                            setFullImage({
                                                url: previewDoc.validIdUrl!,
                                                title: `${previewDoc.residentName} — Valid ID`,
                                                docType: "Valid ID (Resident Verification)",
                                            })
                                        }
                                        className="group relative flex min-h-[260px] max-h-[65vh] items-center justify-center overflow-auto rounded-lg bg-black/70 p-2 cursor-pointer hover:ring-2 hover:ring-emerald-500/50 transition"
                                        title="Click to view full image"
                                    >
                                        <img
                                            src={previewDoc.validIdUrl}
                                            alt="Valid ID Document"
                                            className="max-h-[60vh] w-auto rounded-lg object-contain transition group-hover:opacity-95"
                                        />
                                        <div className="absolute inset-0 flex items-center justify-center bg-black/30 opacity-0 group-hover:opacity-100 transition rounded-lg pointer-events-none">
                                            <span className="rounded-lg bg-zinc-900/90 px-3 py-1.5 text-xs font-medium text-white shadow-lg border border-white/10 flex items-center gap-1.5">
                                                <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0zM10 7v3m0 0v3m0-3h3m-3 0H7" />
                                                </svg>
                                                Click to enlarge
                                            </span>
                                        </div>
                                    </div>
                                ) : (
                                    <div className="flex min-h-[260px] flex-col items-center justify-center rounded-lg border border-dashed border-zinc-700 bg-zinc-900/40 p-6 text-center">
                                        <p className="text-sm font-semibold text-zinc-300">No Valid ID Uploaded</p>
                                        <p className="mt-1 text-xs text-zinc-500">
                                            This resident has not uploaded a Valid ID photo yet.
                                        </p>
                                    </div>
                                )}
                            </div>

                            <div className="flex flex-col rounded-xl border border-white/10 bg-zinc-950/70 p-3">
                                <div className="mb-2.5 flex items-center justify-between">
                                    <div className="flex items-center gap-2">
                                        <span className="text-xs font-bold uppercase tracking-wider text-zinc-200">
                                            Vehicle OR/CR Document
                                        </span>
                                        {previewDoc.orCrUrl ? (
                                            <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-[10px] font-semibold text-emerald-400">
                                                Uploaded
                                            </span>
                                        ) : (
                                            <span className="rounded-full bg-amber-500/20 px-2 py-0.5 text-[10px] font-semibold text-amber-400">
                                                Not Uploaded
                                            </span>
                                        )}
                                    </div>
                                    {previewDoc.orCrUrl && (
                                        <button
                                            type="button"
                                            onClick={() =>
                                                setFullImage({
                                                    url: previewDoc.orCrUrl!,
                                                    title: `${previewDoc.residentName} — Vehicle OR/CR`,
                                                    docType: "Vehicle OR/CR Document",
                                                })
                                            }
                                            className="rounded-md border border-white/15 bg-white/10 px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-white/20 transition cursor-pointer"
                                        >
                                            Open Full Image
                                        </button>
                                    )}
                                </div>
                                {previewDoc.orCrUrl ? (
                                    <div
                                        onClick={() =>
                                            setFullImage({
                                                url: previewDoc.orCrUrl!,
                                                title: `${previewDoc.residentName} — Vehicle OR/CR`,
                                                docType: "Vehicle OR/CR Document",
                                            })
                                        }
                                        className="group relative flex min-h-[260px] max-h-[65vh] items-center justify-center overflow-auto rounded-lg bg-black/70 p-2 cursor-pointer hover:ring-2 hover:ring-emerald-500/50 transition"
                                        title="Click to view full image"
                                    >
                                        <img
                                            src={previewDoc.orCrUrl}
                                            alt="Vehicle OR/CR Document"
                                            className="max-h-[60vh] w-auto rounded-lg object-contain transition group-hover:opacity-95"
                                        />
                                        <div className="absolute inset-0 flex items-center justify-center bg-black/30 opacity-0 group-hover:opacity-100 transition rounded-lg pointer-events-none">
                                            <span className="rounded-lg bg-zinc-900/90 px-3 py-1.5 text-xs font-medium text-white shadow-lg border border-white/10 flex items-center gap-1.5">
                                                <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0zM10 7v3m0 0v3m0-3h3m-3 0H7" />
                                                </svg>
                                                Click to enlarge
                                            </span>
                                        </div>
                                    </div>
                                ) : (
                                    <div className="flex min-h-[260px] flex-col items-center justify-center rounded-lg border border-dashed border-zinc-700 bg-zinc-900/40 p-6 text-center">
                                        <p className="text-sm font-semibold text-zinc-300">No OR/CR Uploaded</p>
                                        <p className="mt-1 text-xs text-zinc-500">
                                            This resident has not uploaded a Vehicle OR/CR photo yet.
                                        </p>
                                    </div>
                                )}
                            </div>
                        </div>
                    </div>
                </div>
            )}

            {fullImage && createPortal(
                <div
                    className="fixed inset-0 z-[10000] flex flex-col bg-black/95 backdrop-blur-md animate-fade-in"
                    onClick={() => setFullImage(null)}
                >
                    {/* Top Header / Navigation Bar with prominent Back Button */}
                    <div
                        className="flex items-center justify-between border-b border-white/10 bg-zinc-950/80 px-4 py-3 sm:px-6 z-10"
                        onClick={(e) => e.stopPropagation()}
                    >
                        {/* Prominent Back Button to return to verification modal */}
                        <button
                            type="button"
                            onClick={() => setFullImage(null)}
                            className="inline-flex items-center gap-2 rounded-lg bg-emerald-600 px-3.5 py-2 text-xs font-semibold text-white shadow-md hover:bg-emerald-500 active:bg-emerald-700 transition cursor-pointer"
                        >
                            <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.5} d="M10 19l-7-7m0 0l7-7m-7 7h18" />
                            </svg>
                            <span>Back</span>
                        </button>

                        {/* Document Title / Info */}
                        <div className="text-center px-4 max-w-xl truncate">
                            <h4 className="text-sm font-bold text-white truncate">{fullImage.title}</h4>
                            <p className="text-[11px] text-zinc-400">{fullImage.docType}</p>
                        </div>

                        {/* Right Actions: Open in new tab + Close Button */}
                        <div className="flex items-center gap-2">
                            <a
                                href={fullImage.url}
                                target="_blank"
                                rel="noreferrer"
                                title="Open original file in new browser tab"
                                className="inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/10 px-3 py-2 text-xs font-medium text-zinc-200 hover:bg-white/20 hover:text-white transition"
                            >
                                <svg className="h-4 w-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M10 6H6a2 2 0 00-2 2v10a2 2 0 002 2h10a2 2 0 002-2v-4M14 4h6m0 0v6m0-6L10 14" />
                                </svg>
                                <span className="hidden sm:inline">Open in Tab</span>
                            </a>
                            <button
                                type="button"
                                onClick={() => setFullImage(null)}
                                title="Close (Esc)"
                                className="rounded-lg p-2 text-zinc-400 hover:bg-white/10 hover:text-white transition cursor-pointer"
                            >
                                <svg className="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                                </svg>
                            </button>
                        </div>
                    </div>

                    {/* Center Image Container */}
                    <div className="relative flex-1 flex items-center justify-center p-4 overflow-auto">
                        <img
                            src={fullImage.url}
                            alt={fullImage.title}
                            className="max-h-[85vh] max-w-[95vw] rounded-lg object-contain shadow-2xl border border-white/10"
                            onClick={(e) => e.stopPropagation()}
                        />
                    </div>

                    {/* Footer Hint */}
                    <div className="border-t border-white/5 bg-zinc-950/40 px-4 py-2 text-center text-[11px] text-zinc-500">
                        Click anywhere outside or press <kbd className="rounded border border-white/20 bg-white/5 px-1.5 py-0.5 text-zinc-300 font-mono text-[10px]">Esc</kbd> or click <span className="font-semibold text-zinc-300">Back</span> to return to the verification details
                    </div>
                </div>,
                document.body
            )}
        </div>,
        document.body
    );
};

const InfoItem = ({ label, value }: { label: string; value: string }) => (
    <div className="rounded-xl border border-zinc-200/80 bg-zinc-50/50 p-3.5 dark:border-zinc-800/80 dark:bg-zinc-900/40">
        <p className="text-[11px] font-semibold uppercase tracking-wider text-zinc-400 dark:text-zinc-500">{label}</p>
        <p className="mt-1 text-sm font-medium text-zinc-800 dark:text-zinc-200 break-words">{value}</p>
    </div>
);

const Head = ({ children }: { children: ReactNode }) => (
    <th className="px-6 py-3 text-left text-xs font-medium uppercase tracking-wider text-zinc-500 dark:text-zinc-400">{children}</th>
);

const fullName = (resident: ResidentRow) => [resident.first_name, resident.middle_name, resident.last_name].filter(Boolean).join(" ");
const limitText = (value: string, limit: number) => value.length > limit ? `${value.slice(0, limit)}...` : value;

export default ResidentsPage;
