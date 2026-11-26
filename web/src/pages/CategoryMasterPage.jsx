import { useCallback, useEffect, useState } from "react";
import { Pencil, Plus, Trash2 } from "lucide-react";
import toast from "react-hot-toast";
import { useCategoryStore } from "../store/categoryStore";
import { useOrderStore } from "../store/orderStore";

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

const initialForm = (category) => ({
  name: category?.name ?? "",
  slug: category?.slug ?? "",
  icon: category?.icon ?? "",
  sort_order: category ? String(category.sort_order) : "",
});

// FR-W09: form tambah/ubah kategori; slug kosong dibuat otomatis dari nama.
const CategoryFormDialog = ({ category, pending, onClose, onSubmit }) => {
  const [form, setForm] = useState(() => initialForm(category));

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  const handleSubmit = (event) => {
    event.preventDefault();
    onSubmit({
      name: form.name.trim(),
      slug: form.slug.trim(),
      icon: form.icon.trim() || null,
      sort_order: form.sort_order === "" ? null : Number(form.sort_order),
    });
  };

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="category-form-title"
      onClose={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box max-w-xl">
        <h2 id="category-form-title" className="font-display text-xl font-semibold">
          {category ? `Edit ${category.name}` : "Tambah Kategori"}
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
              <span className="mb-1 block text-sm font-semibold">Slug</span>
              <input
                maxLength={100}
                value={form.slug}
                onChange={setField("slug")}
                placeholder="otomatis dari nama bila kosong"
                className="input w-full font-mono"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Ikon (opsional)
              </span>
              <input
                maxLength={100}
                value={form.icon}
                onChange={setField("icon")}
                placeholder="mis. coffee"
                className="input w-full font-mono"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Urutan tampil
              </span>
              <input
                type="number"
                min={0}
                value={form.sort_order}
                onChange={setField("sort_order")}
                placeholder="otomatis di akhir"
                className="input w-full font-mono tabular-nums"
              />
            </label>
          </div>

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

// FR-W09 / FE-06: halaman Master Kategori (khusus admin, dijaga AdminRoute).
const CategoryMasterPage = () => {
  const categories = useCategoryStore((state) => state.categories);
  const status = useCategoryStore((state) => state.status);
  const error = useCategoryStore((state) => state.error);
  const pendingId = useCategoryStore((state) => state.pendingId);
  const loadCategories = useCategoryStore((state) => state.loadCategories);
  const saveCategory = useCategoryStore((state) => state.saveCategory);
  const removeCategory = useCategoryStore((state) => state.removeCategory);
  const outletId = useOrderStore((state) => state.outletId);

  const [editing, setEditing] = useState(null);
  // { category, menuCount } — menuCount diisi saat DELETE ditolak CATEGORY_IN_USE.
  const [deleting, setDeleting] = useState(null);

  useEffect(() => {
    loadCategories(outletId);
  }, [loadCategories, outletId]);

  const handleSave = async (payload) => {
    const categoryId = editing?.category?.id ?? null;
    try {
      await saveCategory(categoryId, payload);
      toast.success(
        categoryId ? "Kategori diperbarui." : "Kategori ditambahkan.",
      );
      setEditing(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan kategori."));
    }
  };

  const handleDelete = async () => {
    try {
      await removeCategory(deleting.category.id);
      toast.success(`${deleting.category.name} dihapus.`);
      setDeleting(null);
    } catch (err) {
      const body = err.response?.data?.error;
      if (body?.code === "CATEGORY_IN_USE") {
        setDeleting((prev) => ({
          ...prev,
          menuCount: body.details?.menu_count ?? 0,
        }));
        return;
      }
      toast.error(errorMessage(err, "Gagal menghapus kategori."));
      setDeleting(null);
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center justify-between gap-2">
        <p className="text-sm text-base-content/60">
          Kategori diurutkan berdasarkan urutan tampil.
        </p>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={() => setEditing({ category: null })}
        >
          <Plus aria-hidden="true" size={16} />
          Tambah Kategori
        </button>
      </div>

      {error && <p role="alert" className="alert alert-error text-sm">{error}</p>}

      {(status === "idle" || status === "loading") && !error && (
        <p className="text-sm text-base-content/60">Memuat kategori…</p>
      )}

      <div className="overflow-x-auto rounded-box border border-base-300 bg-base-100">
        <table className="table">
          <thead>
            <tr>
              <th scope="col">Kategori</th>
              <th scope="col">Slug</th>
              <th scope="col" className="text-right">Urutan</th>
              <th scope="col" className="text-right">Jumlah Menu</th>
              <th scope="col" className="text-right">Aksi</th>
            </tr>
          </thead>
          <tbody>
            {status !== "idle" && categories.length === 0 && (
              <tr>
                <td colSpan={5} className="py-6 text-center text-sm text-base-content/50">
                  Belum ada kategori.
                </td>
              </tr>
            )}

            {categories.map((category) => {
              const busy = pendingId === category.id;
              return (
                <tr key={category.id}>
                  <td>
                    <p className="text-sm font-semibold">{category.name}</p>
                    <p className="font-mono text-xs text-base-content/50">
                      {category.icon ?? "—"}
                    </p>
                  </td>
                  <td className="font-mono text-sm">{category.slug}</td>
                  <td className="text-right font-mono text-sm tabular-nums">
                    {category.sort_order}
                  </td>
                  <td className="text-right font-mono text-sm tabular-nums">
                    {category.menu_count}
                  </td>
                  <td className="text-right whitespace-nowrap">
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs"
                      onClick={() => setEditing({ category })}
                      aria-label={`Edit ${category.name}`}
                    >
                      <Pencil aria-hidden="true" size={14} />
                    </button>
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs text-error"
                      onClick={() => setDeleting({ category, menuCount: null })}
                      disabled={busy}
                      aria-label={`Hapus ${category.name}`}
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

      {editing && (
        <CategoryFormDialog
          category={editing.category}
          pending={pendingId === (editing.category?.id ?? "new")}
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
          aria-labelledby="category-delete-title"
          onClose={() => setDeleting(null)}
          onClick={(event) => {
            if (event.target === event.currentTarget) setDeleting(null);
          }}
        >
          <div className="modal-box">
            <h2
              id="category-delete-title"
              className="font-display text-xl font-semibold"
            >
              Hapus kategori?
            </h2>
            <p className="mt-2 text-sm text-base-content/80">
              Kategori <strong>{deleting.category.name}</strong> akan dihapus.
            </p>

            {deleting.menuCount !== null && (
              <div role="alert" className="alert alert-warning mt-3 text-sm">
                <p>
                  Kategori masih dipakai <strong>{deleting.menuCount}</strong>{" "}
                  menu. Pindahkan atau hapus menu tersebut lebih dulu.
                </p>
              </div>
            )}

            <div className="modal-action">
              <button
                type="button"
                className="btn btn-ghost"
                onClick={() => setDeleting(null)}
                disabled={pendingId === deleting.category.id}
              >
                Kembali
              </button>
              <button
                type="button"
                className="btn btn-error"
                onClick={handleDelete}
                disabled={
                  pendingId === deleting.category.id ||
                  deleting.menuCount !== null
                }
                aria-busy={pendingId === deleting.category.id}
              >
                {pendingId === deleting.category.id ? "Menghapus…" : "Ya, Hapus"}
              </button>
            </div>
          </div>
        </dialog>
      )}
    </div>
  );
};

export default CategoryMasterPage;