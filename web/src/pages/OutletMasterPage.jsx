import { useCallback, useEffect, useState } from "react";
import { Pencil, Plus, Search, Trash2 } from "lucide-react";
import toast from "react-hot-toast";
import Pagination from "../components/Pagination";
import { TableSkeleton } from "../components/Skeleton";
import { useOutletStore } from "../store/outletStore";
import { randomCode } from "../utils/code";

// Envelope error: 422 validasi menaruh pesan per-field di `details.fields`.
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

const initialForm = (outlet, defaultCode = "") => ({
  code: outlet?.code ?? defaultCode,
  name: outlet?.name ?? "",
  location_detail: outlet?.location_detail ?? "",
  open_time: outlet?.open_time?.slice(0, 5) ?? "",
  close_time: outlet?.close_time?.slice(0, 5) ?? "",
  is_active: outlet ? outlet.is_active : true,
});

// FR-W07: form tambah/ubah outlet admin (daisyui <dialog>).
const OutletFormDialog = ({ outlet, defaultCode, pending, onClose, onSubmit }) => {
  const [form, setForm] = useState(() => initialForm(outlet, defaultCode));
  const [clientError, setClientError] = useState("");

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  const handleSubmit = (event) => {
    event.preventDefault();
    // BR-07: jam tutup harus setelah jam buka.
    if (form.close_time <= form.open_time) {
      setClientError("Jam tutup harus setelah jam buka.");
      return;
    }
    onSubmit({
      code: form.code.trim(),
      name: form.name.trim(),
      location_detail: form.location_detail.trim(),
      open_time: form.open_time,
      close_time: form.close_time,
      is_active: form.is_active,
    });
  };

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="outlet-form-title"
      onClose={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box max-w-xl">
        <h2 id="outlet-form-title" className="font-display text-xl font-semibold">
          {outlet ? `Edit ${outlet.name}` : "Tambah Outlet"}
        </h2>

        <form onSubmit={handleSubmit} className="mt-4 space-y-3">
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Kode</span>
              <input
                value={form.code}
                readOnly // kode dibuat sistem (OUT-XXXXXX acak): identitas outlet, tak boleh diedit
                className="input w-full cursor-default bg-base-200 font-mono text-base-content/60"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Nama</span>
              <input
                required
                maxLength={100}
                value={form.name}
                onChange={setField("name")}
                placeholder="contoh: KopiKita Cabang Melati"
                className="input w-full"
              />
            </label>
          </div>

          <label className="block">
            <span className="mb-1 block text-sm font-semibold">Lokasi</span>
            <input
              required
              maxLength={255}
              value={form.location_detail}
              onChange={setField("location_detail")}
              placeholder="contoh: Jl. Melati No. 12, Bandung"
              className="input w-full"
            />
          </label>

          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Jam buka
              </span>
              <input
                required
                type="time"
                value={form.open_time}
                onChange={setField("open_time")}
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Jam tutup
              </span>
              <input
                required
                type="time"
                value={form.close_time}
                onChange={setField("close_time")}
                className="input w-full"
              />
            </label>
          </div>

          {clientError && (
            <p role="alert" className="alert alert-error text-sm">
              {clientError}
            </p>
          )}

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
            Outlet aktif
          </label>

          {/* FR-W07: peringatan dampak hanya saat mengubah outlet */}
          {outlet && !form.is_active && (
            <p className="alert alert-warning text-xs">
              Outlet tidak muncul di aplikasi pelanggan dan tidak bisa menerima
              pesanan baru.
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

// FR-W07 / FE-06: halaman Master Outlet (khusus admin, dijaga AdminRoute).
const OutletMasterPage = () => {
  const outlets = useOutletStore((state) => state.outlets);
  const pagination = useOutletStore((state) => state.pagination);
  const filters = useOutletStore((state) => state.filters);
  const status = useOutletStore((state) => state.status);
  const error = useOutletStore((state) => state.error);
  const pendingId = useOutletStore((state) => state.pendingId);
  const setFilter = useOutletStore((state) => state.setFilter);
  const loadOutlets = useOutletStore((state) => state.loadOutlets);
  const saveOutlet = useOutletStore((state) => state.saveOutlet);
  const removeOutlet = useOutletStore((state) => state.removeOutlet);

  const [query, setQuery] = useState("");
  // null = dialog tertutup; { outlet: null } = tambah; { outlet } = edit.
  const [editing, setEditing] = useState(null);
  // { outlet, inUse } — inUse diisi saat DELETE ditolak OUTLET_IN_USE.
  const [deleting, setDeleting] = useState(null);

  useEffect(() => {
    const timer = setTimeout(() => setFilter("search", query), 400);
    return () => clearTimeout(timer);
  }, [query, setFilter]);

  useEffect(() => {
    loadOutlets();
  }, [loadOutlets, filters]);

  const handleSave = async (payload) => {
    const outletId = editing?.outlet?.id ?? null;
    try {
      await saveOutlet(outletId, payload);
      toast.success(outletId ? "Outlet diperbarui." : "Outlet ditambahkan.");
      setEditing(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan outlet."));
    }
  };

  const handleDelete = async () => {
    try {
      await removeOutlet(deleting.outlet.id);
      toast.success(`${deleting.outlet.name} dihapus.`);
      setDeleting(null);
    } catch (err) {
      const body = err.response?.data?.error;
      if (body?.code === "OUTLET_IN_USE") {
        setDeleting((prev) => ({ ...prev, inUse: body.details }));
        return;
      }
      toast.error(errorMessage(err, "Gagal menghapus outlet."));
      setDeleting(null);
    }
  };

  const loading = !error && (status === "idle" || status === "loading");
  const showSkeleton = loading && outlets.length === 0;
  const refreshing = status === "loading" && outlets.length > 0;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center gap-2 sm:justify-between">
        <div className="relative w-full flex-1 sm:w-[250px] sm:flex-none">
          <Search
            aria-hidden="true"
            size={16}
            className="pointer-events-none absolute w-full top-1/2 left-3 -translate-y-1/2 text-base-content/50"
          />
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Cari nama atau kode outlet"
            aria-label="Cari outlet"
            className="input input-sm w-full"
          />
        </div>

        <button
          type="button"
          className="btn btn-primary btn-sm shrink-0"
          onClick={() => setEditing({ outlet: null })}
        >
          <Plus aria-hidden="true" size={16} />
          Tambah Outlet
        </button>
      </div>

      {error && <p role="alert" className="alert alert-error text-sm">{error}</p>}

      {loading && (
        <p role="status" className="sr-only">
          Memuat daftar outlet…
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
              <th scope="col">Outlet</th>
              <th scope="col">Lokasi</th>
              <th scope="col">Jam Operasional</th>
              <th scope="col">Status</th>
              <th scope="col" className="text-right">Aksi</th>
            </tr>
          </thead>
          <tbody>
            {showSkeleton && <TableSkeleton columns={5} />}

            {!loading && outlets.length === 0 && (
              <tr>
                <td colSpan={5} className="py-6 text-center text-sm text-base-content/50">
                  Tidak ada outlet yang cocok.
                </td>
              </tr>
            )}

            {!showSkeleton && outlets.map((outlet) => {
              const busy = pendingId === outlet.id;
              return (
                <tr key={outlet.id}>
                  <td>
                    <p className="text-sm font-semibold">{outlet.name}</p>
                    <p className="font-mono text-xs text-base-content/50">
                      {outlet.code}
                    </p>
                  </td>
                  <td className="text-sm">{outlet.location_detail}</td>
                  <td className="font-mono text-sm tabular-nums">
                    {outlet.open_time.slice(0, 5)}–{outlet.close_time.slice(0, 5)}
                  </td>
                  <td>
                    <span
                      className={`badge badge-sm ${
                        outlet.is_active
                          ? "badge-success"
                          : "badge-ghost text-base-content/50"
                      }`}
                    >
                      {outlet.is_active ? "Aktif" : "Nonaktif"}
                    </span>
                  </td>
                  <td className="text-right whitespace-nowrap">
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs"
                      onClick={() => setEditing({ outlet })}
                      aria-label={`Edit ${outlet.name}`}
                    >
                      <Pencil aria-hidden="true" size={14} />
                    </button>
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs text-error"
                      onClick={() => setDeleting({ outlet, inUse: null })}
                      disabled={busy}
                      aria-label={`Hapus ${outlet.name}`}
                    >
                      <Trash2 aria-hidden="true" size={14} />
                    </button>
                  </td>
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
        <OutletFormDialog
          outlet={editing.outlet}
          defaultCode={randomCode("OUT-")}
          pending={pendingId === (editing.outlet?.id ?? "new")}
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
          aria-labelledby="outlet-delete-title"
          aria-describedby="outlet-delete-desc"
          onClose={() => setDeleting(null)}
          onClick={(event) => {
            if (event.target === event.currentTarget) setDeleting(null);
          }}
        >
          <div className="modal-box">
            <h2 id="outlet-delete-title" className="font-display text-xl font-semibold">
              Hapus outlet?
            </h2>
            <p id="outlet-delete-desc" className="mt-2 text-sm text-base-content/80">
              <strong>{deleting.outlet.name}</strong> akan dihapus. Outlet tidak
              bisa dihapus jika masih ada pesanan aktif atau barista aktif.
            </p>

            {deleting.inUse && (
              <div role="alert" className="alert alert-warning mt-3 text-sm">
                <p>
                  Outlet masih memiliki{" "}
                  <strong>{deleting.inUse.active_orders ?? 0}</strong> pesanan
                  aktif dan{" "}
                  <strong>{deleting.inUse.active_staff ?? 0}</strong> staf aktif.
                  Selesaikan atau nonaktifkan stafnya lebih dulu.
                </p>
              </div>
            )}

            <div className="modal-action">
              <button
                type="button"
                className="btn btn-ghost"
                onClick={() => setDeleting(null)}
                disabled={pendingId === deleting.outlet.id}
              >
                Kembali
              </button>
              <button
                type="button"
                className="btn btn-error"
                onClick={handleDelete}
                disabled={pendingId === deleting.outlet.id || Boolean(deleting.inUse)}
                aria-busy={pendingId === deleting.outlet.id}
              >
                {pendingId === deleting.outlet.id ? "Menghapus…" : "Ya, Hapus"}
              </button>
            </div>
          </div>
        </dialog>
      )}
    </div>
  );
};

export default OutletMasterPage;