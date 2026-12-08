import { useEffect, useState, type FormEvent } from "react";
import { createPortal } from "react-dom";
import GateAccessService from "../../services/GateAccessService";
import GenderService from "../../services/GenderService";
import type { ResidentRow } from "../../interfaces/GateInterface";
import Spinner from "../../components/Spinner/Spinner";

interface GenderOption {
    gender_id: number;
    gender: string;
}

interface ResidentFormModalProps {
    resident: ResidentRow | null; // null = Add mode, non-null = Edit mode
    onClose: () => void;
    onSaved: (saved: ResidentRow, message: string) => void;
}

const VEHICLE_TYPES = ["Sedan", "SUV", "Pickup", "Van", "Hatchback", "MPV", "Motorcycle", "Other"];

const ResidentFormModal = ({ resident, onClose, onSaved }: ResidentFormModalProps) => {
    const isEdit = Boolean(resident);

    const [genders, setGenders] = useState<GenderOption[]>([]);
    const [firstName, setFirstName] = useState(resident?.first_name || "");
    const [middleName, setMiddleName] = useState(resident?.middle_name || "");
    const [lastName, setLastName] = useState(resident?.last_name || "");
    const [genderId, setGenderId] = useState<string>(resident?.gender?.gender_id ? String(resident.gender.gender_id) : "");
    const [birthDate, setBirthDate] = useState(resident?.birth_date ? String(resident.birth_date).slice(0, 10) : "");
    const [contactNumber, setContactNumber] = useState(resident?.contact_number || "");
    const [address, setAddress] = useState(resident?.address || "");
    const [email, setEmail] = useState(resident?.email || "");
    const [username, setUsername] = useState(resident?.username || "");
    const [password, setPassword] = useState("");
    const [passwordConfirmation, setPasswordConfirmation] = useState("");

    // Optional initial vehicle when creating a new resident
    const [includeVehicle, setIncludeVehicle] = useState(false);
    const [plateNumber, setPlateNumber] = useState("");
    const [carModel, setCarModel] = useState("Sedan");
    const [carColor, setCarColor] = useState("");

    const [saving, setSaving] = useState(false);
    const [error, setError] = useState<string | null>(null);

    useEffect(() => {
        GenderService.loadPublicGenders()
            .then((res) => {
                const list: GenderOption[] = res.data?.genders ?? [];
                setGenders(list);
                if (!genderId && list.length > 0) {
                    setGenderId(String(list[0].gender_id));
                }
            })
            .catch(() => {});
    }, []); // eslint-disable-line react-hooks/exhaustive-deps

    const handleSubmit = async (e: FormEvent) => {
        e.preventDefault();
        setError(null);

        if (!firstName.trim() || !lastName.trim()) {
            setError("First name and last name are required.");
            return;
        }
        if (!/^[0-9]{11}$/.test(contactNumber.trim())) {
            setError("Contact number must be exactly 11 digits (e.g. 09171234567).");
            return;
        }
        if (!isEdit && password.length < 6) {
            setError("Password must be at least 6 characters.");
            return;
        }
        if (password && password !== passwordConfirmation) {
            setError("Passwords do not match.");
            return;
        }
        if (!isEdit && includeVehicle && (!plateNumber.trim() || !carColor.trim())) {
            setError("Please enter plate number and vehicle color, or turn off the initial vehicle toggle.");
            return;
        }

        const payload: Record<string, unknown> = {
            first_name: firstName.trim(),
            middle_name: middleName.trim() || null,
            last_name: lastName.trim(),
            gender: Number(genderId),
            birth_date: birthDate,
            contact_number: contactNumber.trim(),
            address: address.trim(),
            email: email.trim(),
        };

        if (username.trim()) {
            payload.username = username.trim();
        }
        if (password) {
            payload.password = password;
            payload.password_confirmation = passwordConfirmation;
        }
        if (!isEdit && includeVehicle) {
            payload.vehicles = [
                {
                    plate_number: plateNumber.trim().toUpperCase(),
                    car_model: carModel,
                    car_color: carColor.trim(),
                    is_primary: true,
                },
            ];
        }

        setSaving(true);
        try {
            const res = isEdit && resident
                ? await GateAccessService.updateResident(resident.user_id, payload)
                : await GateAccessService.storeResident(payload);

            const saved: ResidentRow = res.data.resident;
            onSaved(saved, res.data.message || (isEdit ? "Resident updated." : "Resident created."));
        } catch (err: unknown) {
            const axiosErr = err as { response?: { data?: { message?: string; errors?: Record<string, string[]> } } };
            const fieldErrors = axiosErr.response?.data?.errors;
            if (fieldErrors) {
                const firstKey = Object.keys(fieldErrors)[0];
                setError(fieldErrors[firstKey]?.[0] || axiosErr.response?.data?.message || "Validation failed.");
            } else {
                setError(axiosErr.response?.data?.message || "Failed to save resident.");
            }
        } finally {
            setSaving(false);
        }
    };

    return createPortal(
        <div className="fixed inset-0 z-[100000] overflow-y-auto">
            <div className="flex min-h-screen items-center justify-center p-4 sm:p-6">
                <button
                    type="button"
                    aria-label="Close modal"
                    onClick={onClose}
                    className="fixed inset-0 bg-black/75 backdrop-blur-sm cursor-pointer"
                />
                <div className="relative z-10 w-full max-w-2xl overflow-hidden rounded-2xl border border-zinc-200 bg-white shadow-2xl dark:border-zinc-800 dark:bg-[#18181b] text-zinc-900 dark:text-zinc-100">
                    <div className="flex items-center justify-between border-b border-zinc-200 px-6 py-4 dark:border-zinc-800">
                        <div>
                            <h3 className="text-lg font-bold">
                                {isEdit ? "Edit Resident Profile" : "Add New Resident"}
                            </h3>
                            <p className="text-xs text-zinc-500 dark:text-zinc-400">
                                {isEdit
                                    ? "Update resident details or reset their account password."
                                    : "Create a resident account. Welcome credentials will be emailed automatically."}
                            </p>
                        </div>
                        <button
                            type="button"
                            onClick={onClose}
                            className="rounded-lg p-2 text-zinc-400 hover:bg-zinc-100 hover:text-zinc-600 dark:hover:bg-zinc-800 dark:hover:text-zinc-200 cursor-pointer"
                        >
                            <svg className="h-5 w-5" viewBox="0 0 24 24" fill="none" stroke="currentColor">
                                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M6 18L18 6M6 6l12 12" />
                            </svg>
                        </button>
                    </div>

                    <form onSubmit={handleSubmit} className="max-h-[78vh] overflow-y-auto p-6 space-y-5">
                        {error && (
                            <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs font-medium text-red-600 dark:text-red-400">
                                {error}
                            </div>
                        )}

                        <div className="grid gap-4 sm:grid-cols-3">
                            <Field label="First Name *">
                                <input
                                    required
                                    value={firstName}
                                    onChange={(e) => setFirstName(e.target.value)}
                                    className={inputCls}
                                    placeholder="Juan"
                                />
                            </Field>
                            <Field label="Middle Name">
                                <input
                                    value={middleName}
                                    onChange={(e) => setMiddleName(e.target.value)}
                                    className={inputCls}
                                    placeholder="Santos (optional)"
                                />
                            </Field>
                            <Field label="Last Name *">
                                <input
                                    required
                                    value={lastName}
                                    onChange={(e) => setLastName(e.target.value)}
                                    className={inputCls}
                                    placeholder="Dela Cruz"
                                />
                            </Field>
                        </div>

                        <div className="grid gap-4 sm:grid-cols-3">
                            <Field label="Gender *">
                                <select
                                    required
                                    value={genderId}
                                    onChange={(e) => setGenderId(e.target.value)}
                                    className={inputCls}
                                >
                                    <option value="">Select gender</option>
                                    {genders.map((g) => (
                                        <option key={g.gender_id} value={g.gender_id}>
                                            {g.gender}
                                        </option>
                                    ))}
                                </select>
                            </Field>
                            <Field label="Birthdate *">
                                <input
                                    required
                                    type="date"
                                    value={birthDate}
                                    onChange={(e) => setBirthDate(e.target.value)}
                                    className={inputCls}
                                />
                            </Field>
                            <Field label="Contact Number (11 digits) *">
                                <input
                                    required
                                    value={contactNumber}
                                    onChange={(e) => setContactNumber(e.target.value.replace(/\D/g, "").slice(0, 11))}
                                    className={inputCls}
                                    placeholder="09171234567"
                                />
                            </Field>
                        </div>

                        <Field label="Address (Block / Lot / Street) *">
                            <input
                                required
                                value={address}
                                onChange={(e) => setAddress(e.target.value)}
                                className={inputCls}
                                placeholder="Block 4 Lot 12 Oakwood Subdivision"
                            />
                        </Field>

                        <div className="grid gap-4 sm:grid-cols-2">
                            <Field label="Email Address *">
                                <input
                                    required
                                    type="email"
                                    value={email}
                                    onChange={(e) => setEmail(e.target.value)}
                                    className={inputCls}
                                    placeholder="resident@example.com"
                                />
                            </Field>
                            <Field label={isEdit ? "Username *" : "Username (auto-generated if blank)"}>
                                <input
                                    required={isEdit}
                                    value={username}
                                    onChange={(e) => setUsername(e.target.value)}
                                    className={inputCls}
                                    placeholder="juan.delacruz"
                                />
                            </Field>
                        </div>

                        <div className="rounded-xl border border-zinc-200 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-900/50 space-y-3">
                            <p className="text-xs font-bold uppercase tracking-wider text-zinc-500">
                                {isEdit ? "Reset Password (Optional — leave blank to keep current)" : "Account Password *"}
                            </p>
                            <div className="grid gap-4 sm:grid-cols-2">
                                <Field label={isEdit ? "New Password" : "Password *"}>
                                    <input
                                        type="password"
                                        required={!isEdit}
                                        value={password}
                                        onChange={(e) => setPassword(e.target.value)}
                                        className={inputCls}
                                        placeholder="Min. 6 characters"
                                    />
                                </Field>
                                <Field label="Confirm Password">
                                    <input
                                        type="password"
                                        required={!isEdit || Boolean(password)}
                                        value={passwordConfirmation}
                                        onChange={(e) => setPasswordConfirmation(e.target.value)}
                                        className={inputCls}
                                        placeholder="Re-enter password"
                                    />
                                </Field>
                            </div>
                        </div>

                        {!isEdit && (
                            <div className="rounded-xl border border-zinc-200 bg-zinc-50/70 p-4 dark:border-zinc-800 dark:bg-zinc-900/50 space-y-3">
                                <label className="flex items-center justify-between cursor-pointer">
                                    <div>
                                        <p className="text-xs font-bold uppercase tracking-wider text-zinc-700 dark:text-zinc-200">
                                            Add Initial Vehicle (Optional)
                                        </p>
                                        <p className="text-[11px] text-zinc-500">
                                            You can also add more vehicles anytime from the resident's Details view.
                                        </p>
                                    </div>
                                    <input
                                        type="checkbox"
                                        checked={includeVehicle}
                                        onChange={(e) => setIncludeVehicle(e.target.checked)}
                                        className="h-4 w-4 accent-emerald-600 cursor-pointer"
                                    />
                                </label>
                                {includeVehicle && (
                                    <div className="grid gap-3 sm:grid-cols-3 pt-2">
                                        <Field label="Plate Number *">
                                            <input
                                                value={plateNumber}
                                                onChange={(e) => setPlateNumber(e.target.value.toUpperCase())}
                                                className={`${inputCls} font-mono uppercase`}
                                                placeholder="ABC 1234"
                                            />
                                        </Field>
                                        <Field label="Vehicle Type *">
                                            <select
                                                value={carModel}
                                                onChange={(e) => setCarModel(e.target.value)}
                                                className={inputCls}
                                            >
                                                {VEHICLE_TYPES.map((t) => (
                                                    <option key={t} value={t}>{t}</option>
                                                ))}
                                            </select>
                                        </Field>
                                        <Field label="Color *">
                                            <input
                                                value={carColor}
                                                onChange={(e) => setCarColor(e.target.value)}
                                                className={inputCls}
                                                placeholder="White"
                                            />
                                        </Field>
                                    </div>
                                )}
                            </div>
                        )}

                        <div className="flex items-center justify-end gap-3 border-t border-zinc-200 pt-4 dark:border-zinc-800">
                            <button
                                type="button"
                                onClick={onClose}
                                disabled={saving}
                                className="rounded-lg border border-zinc-300 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200 cursor-pointer"
                            >
                                Cancel
                            </button>
                            <button
                                type="submit"
                                disabled={saving}
                                className="inline-flex items-center gap-2 rounded-lg bg-emerald-600 px-5 py-2 text-sm font-semibold text-white hover:bg-emerald-500 disabled:opacity-50 cursor-pointer"
                            >
                                {saving && <Spinner size="sm" />}
                                {isEdit ? "Save Changes" : "Create Resident"}
                            </button>
                        </div>
                    </form>
                </div>
            </div>
        </div>,
        document.body
    );
};

const inputCls =
    "w-full rounded-lg border border-zinc-300 bg-white px-3 py-2 text-sm text-zinc-900 focus:border-emerald-500 focus:outline-none focus:ring-2 focus:ring-emerald-500/20 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100";

const Field = ({ label, children }: { label: string; children: React.ReactNode }) => (
    <label className="block space-y-1">
        <span className="text-xs font-semibold text-zinc-600 dark:text-zinc-400">{label}</span>
        {children}
    </label>
);

export default ResidentFormModal;
