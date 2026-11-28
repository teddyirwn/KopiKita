import { useCallback, useEffect, useRef, useState } from "react";
import toast from "react-hot-toast";
import { Eye, EyeOff } from "lucide-react";
import UserAvatar from "../components/UserAvatar";
import {
  changePassword,
  deleteProfilePhoto,
  updateProfile,
  uploadProfilePhoto,
} from "../services/profileService";
import { useAuthStore } from "../store/authStore";
import {
  errorMessage,
  fieldErrors,
  firstError,
  isValidationError,
} from "../utils/apiError";

const PHOTO_TYPES = ["image/jpeg", "image/png", "image/webp"];
const MAX_PHOTO_BYTES = 2 * 1024 * 1024;

const validatePhoto = (file) => {
  if (!PHOTO_TYPES.includes(file.type))
    return "Format harus JPG, PNG, atau WebP.";
  if (file.size > MAX_PHOTO_BYTES) return "Ukuran maksimal 2 MB.";
  return null;
};

const SectionTitle = ({ id, children }) => (
  <h2 id={id} className="font-display text-xl font-semibold">
    {children}
  </h2>
);

// Toggle show/hide; button di dalam <label> jadi preventDefault agar fokus tidak pindah.
const PasswordInput = ({ shown, onToggle, label, inputId, ...props }) => (
  <div className="relative">
    <input
      {...props}
      id={inputId}
      type={shown ? "text" : "password"}
      className="input w-full pr-10"
    />
    <button
      type="button"
      onClick={(event) => {
        event.preventDefault();
        onToggle();
      }}
      className="btn btn-ghost btn-sm btn-square absolute top-1/2 right-0.5 -translate-y-1/2"
      aria-label={shown ? `Sembunyikan ${label}` : `Tampilkan ${label}`}
      aria-pressed={shown}
      aria-controls={inputId}
    >
      {shown ? (
        <EyeOff aria-hidden="true" size={16} />
      ) : (
        <Eye aria-hidden="true" size={16} />
      )}
    </button>
  </div>
);

const FieldError = ({ id, message }) => {
  const text = firstError(message);
  if (!text) return null;

  return (
    <p id={id} role="alert" className="mt-1 text-xs font-semibold text-error">
      {text}
    </p>
  );
};

// FR-W10: ubah nama/email/nomor HP.
const ProfileForm = () => {
  const user = useAuthStore((state) => state.user);
  const setUser = useAuthStore((state) => state.setUser);
  const [form, setForm] = useState(() => ({
    name: user.name ?? "",
    email: user.email ?? "",
    phone_number: user.phone_number ?? "",
  }));
  const [errors, setErrors] = useState({});
  const [pending, setPending] = useState(false);

  const setField = (key) => (event) => {
    setForm((prev) => ({ ...prev, [key]: event.target.value }));
    setErrors((prev) => ({ ...prev, [key]: undefined }));
  };

  const handleSubmit = async (event) => {
    event.preventDefault();
    setPending(true);
    setErrors({});
    try {
      const updated = await updateProfile({
        name: form.name.trim(),
        email: form.email.trim(),
        phone_number: form.phone_number.trim() || null,
      });
      setUser({ ...user, ...updated });
      toast.success("Profil diperbarui.");
    } catch (error) {
      if (isValidationError(error)) setErrors(fieldErrors(error));
      else toast.error(errorMessage(error, "Gagal memperbarui profil."));
    } finally {
      setPending(false);
    }
  };

  return (
    <section
      aria-labelledby="profile-title"
      className="rounded-box border border-base-300 bg-base-100 p-4 sm:p-6"
    >
      <SectionTitle id="profile-title">Profil</SectionTitle>

      <form onSubmit={handleSubmit} noValidate className="mt-4 space-y-3">
        <label className="block">
          <span className="mb-1 block text-sm font-semibold">Nama</span>
          <input
            required
            maxLength={100}
            value={form.name}
            onChange={setField("name")}
            className="input w-full"
            aria-invalid={Boolean(errors.name)}
            aria-describedby={errors.name ? "name-error" : undefined}
          />
          <FieldError id="name-error" message={firstError(errors.name)} />
        </label>

        <div className="flex flex-col gap-3 sm:flex-row">
          <label className="block min-w-0 flex-1">
            <span className="mb-1 block text-sm font-semibold">Email</span>
            <input
              required
              type="email"
              maxLength={150}
              autoComplete="email"
              value={form.email}
              onChange={setField("email")}
              className="input w-full"
              aria-invalid={Boolean(errors.email)}
              aria-describedby={errors.email ? "email-error" : undefined}
            />
            <FieldError id="email-error" message={firstError(errors.email)} />
          </label>

          <label className="block min-w-0 flex-1">
            <span className="mb-1 block text-sm font-semibold">
              Nomor HP (opsional)
            </span>
            <input
              type="tel"
              autoComplete="tel"
              placeholder="08…"
              value={form.phone_number}
              onChange={setField("phone_number")}
              className="input w-full font-mono"
              aria-invalid={Boolean(errors.phone_number)}
              aria-describedby={
                errors.phone_number ? "phone-error" : "phone-hint"
              }
            />
            <FieldError
              id="phone-error"
              message={firstError(errors.phone_number)}
            />
          </label>
        </div>

        <div className="flex justify-end">
          <button
            type="submit"
            className="btn btn-primary"
            disabled={pending}
            aria-busy={pending}
          >
            {pending ? "Menyimpan…" : "Simpan Profil"}
          </button>
        </div>
      </form>
    </section>
  );
};

// Konfirmasi hapus foto profil, pengganti window.confirm agar konsisten dengan dialog lain.
const PhotoDeleteDialog = ({ pending, onClose, onConfirm }) => {
  // Elemen <dialog> baru dibuat saat mount -> tampilkan sebagai modal di top layer.
  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="photo-delete-title"
      aria-describedby="photo-delete-desc"
      onClose={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box">
        <h2 id="photo-delete-title" className="font-display text-xl font-semibold">
          Hapus foto profil
        </h2>
        <p id="photo-delete-desc" className="mt-2 text-sm text-base-content/80">
          Apakah anda yakin ingin menghapus foto profil?
        </p>
        <div className="modal-action">
          <button
            type="button"
            className="btn btn-ghost"
            onClick={onClose}
            disabled={pending}
          >
            Kembali
          </button>
          <button
            type="button"
            className="btn btn-error"
            onClick={onConfirm}
            disabled={pending}
            aria-busy={pending}
          >
            {pending ? "Menghapus…" : "Ya, Hapus"}
          </button>
        </div>
      </div>
    </dialog>
  );
};

// FR-W10: unggah/hapus foto; validasi tipe & ukuran di klien sebelum request.
const PhotoForm = () => {
  const user = useAuthStore((state) => state.user);
  const setUser = useAuthStore((state) => state.setUser);
  const inputRef = useRef(null);
  const [preview, setPreview] = useState(null);
  const [error, setError] = useState(null);
  const [pending, setPending] = useState(false);
  const [confirmOpen, setConfirmOpen] = useState(false);

  useEffect(() => {
    if (!preview) return;
    return () => URL.revokeObjectURL(preview);
  }, [preview]);

  const handlePick = (event) => {
    const file = event.target.files?.[0];
    if (!file) return;

    const validationError = validatePhoto(file);
    if (validationError) {
      setError(validationError);
      setPreview(null);
      event.target.value = "";
      return;
    }

    setError(null);
    setPreview(URL.createObjectURL(file));
  };

  const clearPicker = () => {
    if (inputRef.current) inputRef.current.value = "";
    setPreview(null);
  };

  const handleUpload = async () => {
    const file = inputRef.current?.files?.[0];
    if (!file) return;

    setPending(true);
    try {
      const updated = await uploadProfilePhoto(file);
      setUser({ ...user, ...updated });
      clearPicker();
      toast.success("Foto profil diperbarui.");
    } catch (requestError) {
      setError(errorMessage(requestError, "Gagal mengunggah foto."));
    } finally {
      setPending(false);
    }
  };

  const handleDelete = async () => {
    setPending(true);
    try {
      const updated = await deleteProfilePhoto();
      setUser({ ...user, ...updated });
      clearPicker();
      toast.success("Foto profil dihapus.");
    } catch (requestError) {
      toast.error(errorMessage(requestError, "Gagal menghapus foto."));
    } finally {
      setPending(false);
      setConfirmOpen(false);
    }
  };

  return (
    <section
      aria-labelledby="photo-title"
      className="rounded-box border border-base-300 bg-base-100 p-4 sm:p-6"
    >
      <SectionTitle id="photo-title">Foto Profil</SectionTitle>

      <div className="mt-4 flex flex-wrap items-center justify-center md:justify-start gap-4">
        {preview ? (
          <img
            src={preview}
            alt="Pratinjau foto profil baru"
            className="size-20 shrink-0 rounded-full object-cover"
          />
        ) : (
          <UserAvatar user={user} alt="Foto profil saat ini" />
        )}

        <div className="flex flex-col gap-2">
          <input
            ref={inputRef}
            type="file"
            accept="image/jpeg,image/png,image/webp"
            onChange={handlePick}
            aria-label="Pilih foto profil"
            aria-describedby={error ? "photo-error" : "photo-hint"}
            className="file-input file-input-sm w-full max-w-xs"
          />
          <p id="photo-hint" className="text-xs text-center md:text-left text-base-content/50">
            JPG, PNG, atau WebP. Maksimal 2 MB.
          </p>
          <FieldError id="photo-error" message={error} />

          <div className="flex justify-center md:justify-start gap-2">
            {preview && (
              <button
                type="button"
                className="btn btn-primary btn-sm"
                onClick={handleUpload}
                disabled={pending}
                aria-busy={pending}
              >
                {pending ? "Mengunggah…" : "Simpan Foto"}
              </button>
            )}
            {user.profile_photo_url && (
              <button
                type="button"
                className="btn btn-ghost btn-sm text-error"
                onClick={() => setConfirmOpen(true)}
                disabled={pending}
              >
                Hapus Foto
              </button>
            )}
          </div>
        </div>
      </div>

      {confirmOpen && (
        <PhotoDeleteDialog
          pending={pending}
          onClose={() => setConfirmOpen(false)}
          onConfirm={handleDelete}
        />
      )}
    </section>
  );
};

// FR-W10 / API PUT /profile/password: sesi ini tetap aktif, token lain dicabut backend.
const PasswordForm = () => {
  const [form, setForm] = useState({
    current_password: "",
    password: "",
    password_confirmation: "",
  });
  const [errors, setErrors] = useState({});
  const [pending, setPending] = useState(false);
  const [shown, setShown] = useState({});
  const toggleShown = (key) => () =>
    setShown((prev) => ({ ...prev, [key]: !prev[key] }));

  const setField = (key) => (event) => {
    setForm((prev) => ({ ...prev, [key]: event.target.value }));
    setErrors((prev) => ({ ...prev, [key]: undefined }));
  };

  const handleSubmit = async (event) => {
    event.preventDefault();

    const nextErrors = {};
    if (!form.current_password)
      nextErrors.current_password = "Kata sandi lama wajib diisi.";
    if (form.password.length < 8)
      nextErrors.password = "Kata sandi baru minimal 8 karakter.";
    else if (form.password === form.current_password)
      nextErrors.password = "Kata sandi baru harus berbeda dari yang lama.";
    if (form.password_confirmation !== form.password)
      nextErrors.password_confirmation = "Konfirmasi tidak cocok.";

    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) return;

    setPending(true);
    try {
      await changePassword(form);
      setForm({
        current_password: "",
        password: "",
        password_confirmation: "",
      });
      toast.success("Kata sandi diperbarui. Sesi di perangkat lain berakhir.");
    } catch (error) {
      const code = error.response?.data?.error?.code;
      if (code === "CURRENT_PASSWORD_INVALID")
        setErrors({ current_password: "Kata sandi lama salah." });
      else if (isValidationError(error)) setErrors(fieldErrors(error));
      else toast.error(errorMessage(error, "Gagal mengubah kata sandi."));
    } finally {
      setPending(false);
    }
  };

  return (
    <section
      aria-labelledby="password-title"
      className="rounded-box border border-base-300 bg-base-100 p-4 sm:p-6"
    >
      <SectionTitle id="password-title">Ganti Kata Sandi</SectionTitle>

      <form onSubmit={handleSubmit} noValidate className="mt-4 space-y-3">
        <label className="block">
          <span className="mb-1 block text-sm font-semibold">
            Kata sandi saat ini
          </span>
          <PasswordInput
            inputId="current-password"
            label="kata sandi saat ini"
            shown={Boolean(shown.current_password)}
            onToggle={toggleShown("current_password")}
            required
            autoComplete="current-password"
            value={form.current_password}
            onChange={setField("current_password")}
            aria-invalid={Boolean(errors.current_password)}
            aria-describedby={
              errors.current_password ? "current-password-error" : undefined
            }
          />
          <FieldError
            id="current-password-error"
            message={errors.current_password}
          />
        </label>

        <div className="flex flex-col gap-3 sm:flex-row">
          <label className="block min-w-0 flex-1">
            <span className="mb-1 block text-sm font-semibold">
              Kata sandi baru
            </span>
            <PasswordInput
              inputId="new-password"
              label="kata sandi baru"
              shown={Boolean(shown.password)}
              onToggle={toggleShown("password")}
              required
              autoComplete="new-password"
              value={form.password}
              onChange={setField("password")}
              aria-invalid={Boolean(errors.password)}
              aria-describedby={
                errors.password ? "new-password-error" : undefined
              }
            />
            <FieldError id="new-password-error" message={errors.password} />
          </label>

          <label className="block min-w-0 flex-1">
            <span className="mb-1 block text-sm font-semibold">
              Konfirmasi kata sandi baru
            </span>
            <PasswordInput
              inputId="confirm-password"
              label="konfirmasi kata sandi baru"
              shown={Boolean(shown.password_confirmation)}
              onToggle={toggleShown("password_confirmation")}
              required
              autoComplete="new-password"
              value={form.password_confirmation}
              onChange={setField("password_confirmation")}
              aria-invalid={Boolean(errors.password_confirmation)}
              aria-describedby={
                errors.password_confirmation
                  ? "confirm-password-error"
                  : undefined
              }
            />
            <FieldError
              id="confirm-password-error"
              message={errors.password_confirmation}
            />
          </label>
        </div>

        <div className="flex justify-end">
          <button
            type="submit"
            className="btn btn-primary"
            disabled={pending}
            aria-busy={pending}
          >
            {pending ? "Menyimpan…" : "Ubah Kata Sandi"}
          </button>
        </div>
      </form>
    </section>
  );
};

// FE-08: halaman pengaturan akun staf (semua role, dijaga ProtectedRoute).
const AccountSettingsPage = () => (
  <div className="flex w-full flex-col gap-4">
    <PhotoForm />
    <ProfileForm />
    <PasswordForm />
  </div>
);

export default AccountSettingsPage;
