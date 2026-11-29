import { useCallback, useEffect, useState } from "react";
import { Pencil, Plus, Search, Trash2 } from "lucide-react";
import toast from "react-hot-toast";
import Pagination from "../components/Pagination";
import { TableSkeleton } from "../components/Skeleton";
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
  outlet_id: String(user?.outlet_id ?? ""),
  is_active: user ? user.is_active : true,
});

// Kata sandi default untuk akun yang dibuat admin; diubah sendiri oleh user
// lewat alur ganti/lupa password.
const DEFAULT_PASSWORD = "12345678";

// FR-W08: form tambah/ubah barista. Password dibuat default oleh admin.
const UserFormDialog = ({ user, outlets, pending, onClose, onSubmit }) => {
  const [form, setForm] = useState(() => initialForm(user));

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  // Ganti outlet -> token barista dicabut oleh backend (nonaktif akun tidak diberi badge).
  const willRevoke =
    user && Number(form.outlet_id) !== user.outlet_id;

  const handleSubmit = (event) => {
    event.preventDefault();
    onSubmit({
      name: form.name.trim(),
      email: form.email.trim(),
      phone_number: form.phone_number.trim() || null,
      ...(!user ? { password: DEFAULT_PASSWORD } : {}),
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
                placeholder="contoh: Budi Santoso"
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
                placeholder="contoh: johndoe@gmail.com"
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
                    {outlet.name}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              className="toggle toggle-sm toggle-success"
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
              Pindah outlet atau menonaktifkan akun akan membuat barista ini
              otomatis keluar dari sesinya.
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

  const loading = !error && (status === "idle" || status === "loading");
  const showSkeleton = loading && users.length === 0;
  const refreshing = status === "loading" && users.length > 0;
  const columns = isBarista ? 6 : 4;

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
            className="btn btn-primary"
            onClick={() => setEditing({ user: null })}
          >
            <Plus aria-hidden="true" size={16} />
            Tambah Barista
          </button>
        )}
      </div>

      <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
        <div className="relative w-full sm:order-2 sm:w-[280px]">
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
            className="input input-sm w-full"
          />
        </div>

        <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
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
      </div>

      {error && <p role="alert" className="alert alert-error text-sm">{error}</p>}

      {loading && (
        <p role="status" className="sr-only">
          Memuat daftar pengguna…
        </p>
      )}

      <div
        aria-busy={loading}
        className={`overflow-x-auto rounded-box border border-base-300 bg-base-100 ${
          refreshing ? "opacity-60" : ""
        }`}
      >
        <table className="table whitespace-nowrap">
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
            {showSkeleton && <TableSkeleton columns={columns} />}

            {!loading && users.length === 0 && (
              <tr>
                <td
                  colSpan={columns}
                  className="py-6 text-center text-sm text-base-content/50"
                >
                  Tidak ada {isBarista ? "barista" : "pelanggan"} yang cocok.
                </td>
              </tr>
            )}

            {!showSkeleton && users.map((user) => {
              const busy = pendingId === user.id;
              return (
                <tr key={user.id}>
                  <td className="font-semibold">{user.name}</td>
                  <td>
                    <p className="text-sm">{user.email}</p>
                    {user.phone_number && (
                      <p className="font-mono text-xs text-base-content/50">
                        {user.phone_number}
                      </p>
                    )}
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
              Akun <strong>{deleting.user.name}</strong> akan dihapus.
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