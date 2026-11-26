import { useCallback, useEffect, useState } from "react";
import { Pencil, Plus, Search, Trash2 } from "lucide-react";
import toast from "react-hot-toast";
import Pagination from "../components/Pagination";
import { useOrderStore } from "../store/orderStore";
import { useUserStore } from "../store/userStore";

const errorMessage = (error, fallback) => {
  const body = error.response?.data?.error;
  const fields = body?.details?.fields ?? {};
  return (
    Object.values(fields)
      .flat()
      .find((value) => typeof value === "string") ??
    body?.message ??
    fallback
  );
};

const formatDate = (iso) =>
  iso
    ? new Intl.DateTimeFormat("id-ID", { dateStyle: "medium" }).format(
        new Date(iso),
      )
    : "—";

const initialForm = (user) => ({
  name: user?.name ?? "",
  email: user?.email ?? "",
  phone_number: user?.phone_number ?? "",
  password: "",
  outlet_id: String(user?.outlet_id ?? ""),
  is_active: user ? user.is_active : true,
});

// FR-W08: form tambah/ubah barista. Password kosong = tidak diganti saat edit.
const UserFormDialog = ({ user, outlets, pending, onClose, onSubmit }) => {
  const [form, setForm] = useState(() => initialForm(user));

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  // Password/outlet/status berubah -> token barista dicabut oleh backend.
  const willRevoke =
    user &&
    (form.password !== "" ||
      Number(form.outlet_id) !== user.outlet_id ||
      form.is_active !== user.is_active);

  const handleSubmit = (event) => {
    event.preventDefault();
    onSubmit({
      name: form.name.trim(),
      email: form.email.trim(),
      phone_number: form.phone_number.trim() || null,
      ...(form.password ? { password: form.password } : {}),
      outlet_id: Number(form.outlet_id),
      is_active: form.is_active,
    });
  };

  const currentOutletMissing =
    user?.outlet && !outlets.some((outlet) => outlet.id === user.outlet_id);

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="user-form-title"
      onClose={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box max-w-xl">
        <h2 id="user-form-title" className="font-display text-xl font-semibold">
          {user ? `Edit ${user.name}` : "Tambah Barista"}
        </h2>

        <form onSubmit={handleSubmit} className="mt-4 space-y-3">
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Nama</span>
              <input
                required
                maxLength={100}
                value={form.name}
                onChange={setField("name")}
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Email</span>
              <input
                required
                type="email"
                maxLength={150}
                value={form.email}
                onChange={setField("email")}
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Nomor HP (opsional)
              </span>
              <input
                type="tel"
                value={form.phone_number}
                onChange={setField("phone_number")}
                placeholder="08…"
                className="input w-full font-mono"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Outlet penugasan
              </span>
              <select
                required
                value={form.outlet_id}
                onChange={setField("outlet_id")}
                className="select w-full"
              >
                <option value="" disabled>
                  Pilih outlet
                </option>
                {currentOutletMissing && (
                  <option value={user.outlet_id} disabled>
                    {user.outlet.name} (nonaktif)
                  </option>
                )}
                {outlets.map((outlet) => (
                  <option key={outlet.id} value={outlet.id}>
                    {outlet.code} — {outlet.name}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <label className="block">
            <span className="mb-1 block text-sm font-semibold">
              {user ? "Password baru (opsional)" : "Password"}
            </span>
            <input
              required={!user}
              type="password"
              minLength={8}
              autoComplete="new-password"
              value={form.password}
              onChange={setField("password")}
              className="input w-full"
              placeholder={user ? "Kosongkan jika tidak diganti" : ""}
            />
          </label>

          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              className="toggle toggle-sm"
              checked={form.is_active}
              onChange={(event) =>
                setForm((prev) => ({
                  ...prev,
                  is_active: event.target.checked,
                }))
              }
            />
            Akun aktif
          </label>

          {willRevoke && (
            <p role="alert" className="alert alert-warning text-xs">
              Menyimpan password baru, pindah outlet, atau menonaktifkan akun
              akan membuat barista ini otomatis keluar dari sesinya.
            </p>
          )}

          <div className="modal-action">
            <button
              type="button"
              className="btn btn-ghost"
              onClick={onClose}
              disabled={pending}
            >
              Batal
            </button>
            <button
              type="submit"
              className="btn btn-primary"
              disabled={pending}
              aria-busy={pending}
            >
              {pending ? "Menyimpan…" : "Simpan"}
            </button>
          </div>
        </form>
      </div>
    </dialog>
  );
};

// FR-W08 / FE-06: halaman Master Pengguna (khusus admin, dijaga AdminRoute).
const UserMasterPage = () => {
  const role = useUserStore((state) => state.role);
  const users = useUserStore((state) => state.users);
  const pagination = useUserStore((state) => state.pagination);
  const filters = useUserStore((state) => state.filters);
  const status = useUserStore((state) => state.status);
  const error = useUserStore((state) => state.error);
  const pendingId = useUserStore((state) => state.pendingId);
  const setRole = useUserStore((state) => state.setRole);
  const setFilter = useUserStore((state) => state.setFilter);
  const loadUsers = useUserStore((state) => state.loadUsers);
  const saveUser = useUserStore((state) => state.saveUser);
  const removeUser = useUserStore((state) => state.removeUser);
  const outlets = useOrderStore((state) => state.outlets);

  const [query, setQuery] = useState("");
  const [editing, setEditing] = useState(null);
  const [deleting, setDeleting] = useState(null);
  const isBarista = role === "barista";

  useEffect(() => {
    const timer = setTimeout(() => setFilter("search", query), 400);
    return () => clearTimeout(timer);
  }, [query, setFilter]);

  useEffect(() => {
    loadUsers();
  }, [loadUsers, role, filters]);

  const handleSave = async (payload) => {
    const userId = editing?.user?.id ?? null;
    try {
      await saveUser(userId, payload);
      toast.success(userId ? "Akun barista diperbarui." : "Akun barista dibuat.");
      setEditing(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan akun barista."));
    }
  };

  const handleDelete = async () => {
    try {
      await removeUser(deleting.user.id);
      toast.success(`${deleting.user.name} dihapus.`);
      setDeleting(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menghapus akun barista."));
      setDeleting(null);
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div role="tablist" className="tabs tabs-box w-fit">
          <button
            type="button"
            role="tab"
            aria-selected={isBarista}
            className={`tab ${isBarista ? "tab-active" : ""}`}
            onClick={() => setRole("barista")}
          >
            Barista
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={!isBarista}
            className={`tab ${!isBarista ? "tab-active" : ""}`}
            onClick={() => setRole("customer")}
          >
            Pelanggan
          </button>
        </div>

        {isBarista && (
          <button
            type="button"
            className="btn btn-primary btn-sm"
            onClick={() => setEditing({ user: null })}
          >
            <Plus aria-hidden="true" size={16} />
            Tambah Barista
          </button>
        )}
      </div>

      <div className="flex flex-wrap gap-2">
        <div className="relative w-full sm:w-[280px]">
          <Search
            aria-hidden="true"
            size={16}
            className="pointer-events-none absolute top-1/2 left-3 -translate-y-1/2 text-base-content/50"
          />
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Cari nama, email, atau nomor HP"
            aria-label="Cari pengguna"
            className="input input-sm w-full pl-9"
          />
        </div>

        {isBarista && (
          <label className="w-full sm:w-52">
            <span className="sr-only">Filter outlet</span>
            <select
              className="select select-sm w-full"
              value={filters.outletId}
              onChange={(event) => setFilter("outletId", event.target.value)}
            >
              <option value="">Semua outlet</option>
              {outlets.map((outlet) => (
                <option key={outlet.id} value={outlet.id}>
                  {outlet.name}
                </option>
              ))}
            </select>
          </label>
        )}

        <label className="w-full sm:w-44">
          <span className="sr-only">Filter status</span>
          <select
            className="select select-sm w-full"
            value={filters.isActive}
            onChange={(event) => setFilter("isActive", event.target.value)}
          >
            <option value="">Semua status</option>
            <option value="true">Aktif</option>
            <option value="false">Nonaktif</option>
          </select>
        </label>
      </div>

      {error && <p role="alert" className="alert alert-error text-sm">{error}</p>}

      {(status === "idle" || status === "loading") && !error && (
        <p className="text-sm text-base-content/60">Memuat daftar pengguna…</p>
      )}

      <div className="overflow-x-auto rounded-box border border-base-300 bg-base-100">
        <table className="table">
          <thead>
            <tr>
              <th scope="col">Nama</th>
              <th scope="col">Kontak</th>
              {isBarista && <th scope="col">Outlet</th>}
              <th scope="col">Status</th>
              <th scope="col">Terdaftar</th>
              {isBarista && <th scope="col" className="text-right">Aksi</th>}
            </tr>
          </thead>
          <tbody>
            {status !== "idle" && users.length === 0 && (
              <tr>
                <td
                  colSpan={isBarista ? 6 : 4}
                  className="py-6 text-center text-sm text-base-content/50"
                >
                  Tidak ada {isBarista ? "barista" : "pelanggan"} yang cocok.
                </td>
              </tr>
            )}

            {users.map((user) => {
              const busy = pendingId === user.id;
              return (
                <tr key={user.id}>
                  <td className="font-semibold">{user.name}</td>
                  <td>
                    <p className="text-sm">{user.email}</p>
                    <p className="font-mono text-xs text-base-content/50">
                      {user.phone_number ?? "—"}
                    </p>
                  </td>
                  {isBarista && (
                    <td className="text-sm">
                      {user.outlet
                        ? `${user.outlet.code} — ${user.outlet.name}`
                        : "—"}
                    </td>
                  )}
                  <td>
                    <span
                      className={`badge badge-sm ${
                        user.is_active
                          ? "badge-success"
                          : "badge-ghost text-base-content/50"
                      }`}
                    >
                      {user.is_active ? "Aktif" : "Nonaktif"}
                    </span>
                  </td>
                  <td className="text-sm">{formatDate(user.created_at)}</td>
                  {isBarista && (
                    <td className="text-right whitespace-nowrap">
                      <button
                        type="button"
                        className="btn btn-ghost btn-xs"
                        onClick={() => setEditing({ user })}
                        aria-label={`Edit ${user.name}`}
                      >
                        <Pencil aria-hidden="true" size={14} />
                      </button>
                      <button
                        type="button"
                        className="btn btn-ghost btn-xs text-error"
                        onClick={() => setDeleting({ user })}
                        disabled={busy}
                        aria-label={`Hapus ${user.name}`}
                      >
                        <Trash2 aria-hidden="true" size={14} />
                      </button>
                    </td>
                  )}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      <Pagination
        pagination={pagination}
        onPage={(page) => setFilter("page", page)}
      />

      {editing && (
        <UserFormDialog
          user={editing.user}
          outlets={outlets}
          pending={pendingId === (editing.user?.id ?? "new")}
          onClose={() => setEditing(null)}
          onSubmit={handleSave}
        />
      )}

      {deleting && (
        <dialog
          ref={(node) => {
            if (node && !node.open) node.showModal();
          }}
          className="modal"
          aria-labelledby="user-delete-title"
          onClose={() => setDeleting(null)}
          onClick={(event) => {
            if (event.target === event.currentTarget) setDeleting(null);
          }}
        >
          <div className="modal-box">
            <h2 id="user-delete-title" className="font-display text-xl font-semibold">
              Hapus akun barista?
            </h2>
            <p className="mt-2 text-sm text-base-content/80">
              Akun <strong>{deleting.user.name}</strong> akan dihapus dan
              sesinya dicabut. Riwayat status pesanan yang pernah dibuat tetap
              tersimpan.
            </p>
            <div className="modal-action">
              <button
                type="button"
                className="btn btn-ghost"
                onClick={() => setDeleting(null)}
                disabled={pendingId === deleting.user.id}
              >
                Kembali
              </button>
              <button
                type="button"
                className="btn btn-error"
                onClick={handleDelete}
                disabled={pendingId === deleting.user.id}
                aria-busy={pendingId === deleting.user.id}
              >
                {pendingId === deleting.user.id ? "Menghapus…" : "Ya, Hapus"}
              </button>
            </div>
          </div>
        </dialog>
      )}
    </div>
  );
};

export default UserMasterPage;