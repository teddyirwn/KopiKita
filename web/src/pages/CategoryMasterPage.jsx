import { useCallback, useEffect, useState } from "react";
import {
  CakeSlice,
  Coffee,
  Cookie,
  Croissant,
  CupSoda,
  Donut,
  EggFried,
  Flame,
  GlassWater,
  IceCreamCone,
  Leaf,
  Milk,
  Pencil,
  Plus,
  Salad,
  Sandwich,
  Soup,
  Trash2,
  Utensils,
} from "lucide-react";
import toast from "react-hot-toast";
import { TableSkeleton } from "../components/Skeleton";
import { useCategoryStore } from "../store/categoryStore";
import { useOrderStore } from "../store/orderStore";

// Ikon kategori dari lucide; nilai tersimpan adalah kunci (nama ikon).
const CATEGORY_ICONS = {
  coffee: { label: "Kopi", Icon: Coffee },
  "cup-soda": { label: "Minuman", Icon: CupSoda },
  milk: { label: "Susu", Icon: Milk },
  "egg-fried": { label: "Telur", Icon: EggFried },
  croissant: { label: "Croissant", Icon: Croissant },
  sandwich: { label: "Sandwich", Icon: Sandwich },
  "cake-slice": { label: "Kue", Icon: CakeSlice },
  cookie: { label: "Kue kering", Icon: Cookie },
  donut: { label: "Donat", Icon: Donut },
  "ice-cream-cone": { label: "Es krim", Icon: IceCreamCone },
  salad: { label: "Salad", Icon: Salad },
  soup: { label: "Sup", Icon: Soup },
  "glass-water": { label: "Air", Icon: GlassWater },
  leaf: { label: "Daun", Icon: Leaf },
  flame: { label: "Pedas", Icon: Flame },
  utensils: { label: "Makanan", Icon: Utensils },
};
const ICON_KEYS = Object.keys(CATEGORY_ICONS);
const DEFAULT_ICON = ICON_KEYS[0];

// Urutan tampil saat ini; tie-break id sama seperti backend (server.php:1133).
const orderCategories = (categories) =>
  [...categories].sort((a, b) => a.sort_order - b.sort_order || a.id - b.id);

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

const initialForm = (category, ordered) => ({
  name: category?.name ?? "",
  // Ikon wajib: pakai ikon tersimpan bila valid, selain itu ikon pertama.
  icon: CATEGORY_ICONS[category?.icon] ? category.icon : DEFAULT_ICON,
  // Posisi (1-based) hanya dipakai saat edit; saat tambah backend urutan otomatis.
  position: category
    ? String(ordered.findIndex((other) => other.id === category.id) + 1)
    : "",
});

// FR-W09: form tambah/ubah kategori; slug dibuat backend dari nama.
const CategoryFormDialog = ({ category, categories, pending, onClose, onSubmit }) => {
  // Daftar posisi 1..N dari urutan tampil saat ini.
  const ordered = orderCategories(categories);
  const [form, setForm] = useState(() => initialForm(category, ordered));

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  // Panah kiri/atas & kanan/bawah berpindah ikon (roving tabindex, Tab keluar grup).
  const handleIconKeyDown = (event) => {
    const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[
      event.key
    ];
    if (!step) return;
    event.preventDefault();
    const next =
      ICON_KEYS[
        (ICON_KEYS.indexOf(form.icon) + step + ICON_KEYS.length) %
          ICON_KEYS.length
      ];
    setForm((prev) => ({ ...prev, icon: next }));
    event.currentTarget.parentElement
      .querySelector(`[data-icon="${next}"]`)
      ?.focus();
  };

  const handleSubmit = (event) => {
    event.preventDefault();
    onSubmit({
      name: form.name.trim(),
      icon: form.icon || DEFAULT_ICON,
      // Hanya mode edit yang mengirim posisi; tambah = urutan otomatis backend.
      ...(category ? { position: Number(form.position) } : {}),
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
            <label className={`block ${category ? "" : "sm:col-span-2"}`}>
              <span className="mb-1 block text-sm font-semibold">Nama</span>
              <input
                required
                maxLength={100}
                value={form.name}
                onChange={setField("name")}
                placeholder="contoh: Kopi Susu"
                className="input w-full"
              />
            </label>

            {category && (
              <label className="block">
                <span className="mb-1 block text-sm font-semibold">
                  Posisi
                </span>
                <select
                  required
                  value={form.position}
                  onChange={setField("position")}
                  className="select w-full"
                >
                  {ordered.map((other, index) => (
                    <option key={other.id} value={index + 1}>
                      {index + 1}
                    </option>
                  ))}
                </select>
              </label>
            )}
          </div>

          <div>
            <span
              id="category-icon-label"
              className="mb-1 block text-sm font-semibold"
            >
              Ikon
            </span>
            <div
              role="radiogroup"
              aria-labelledby="category-icon-label"
              aria-required="true"
              className="max-h-48 overflow-y-auto"
            >
              <div className="grid grid-cols-6 gap-2 sm:grid-cols-8">
                {Object.entries(CATEGORY_ICONS).map(([key, { label, Icon }]) => {
                  const selected = form.icon === key;
                  return (
                    <button
                      key={key}
                      type="button"
                      role="radio"
                      aria-checked={selected}
                      aria-label={label}
                      title={label}
                      data-icon={key}
                      tabIndex={selected ? 0 : -1}
                      onClick={() =>
                        setForm((prev) => ({ ...prev, icon: key }))
                      }
                      onKeyDown={handleIconKeyDown}
                      className={`grid h-11 w-11 place-items-center rounded-lg border transition focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none ${
                        selected
                          ? "border-primary bg-primary/15 text-primary"
                          : "border-base-content/10 text-base-content/70 hover:bg-base-content/10"
                      }`}
                    >
                      <Icon aria-hidden="true" size={18} />
                    </button>
                  );
                })}
              </div>
            </div>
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
  const moveCategory = useCategoryStore((state) => state.moveCategory);
  const removeCategory = useCategoryStore((state) => state.removeCategory);
  const outletId = useOrderStore((state) => state.outletId);
  const setOutletId = useOrderStore((state) => state.setOutletId);
  const outlets = useOrderStore((state) => state.outlets);

  const [editing, setEditing] = useState(null);
  // { category, menuCount } — menuCount diisi saat DELETE ditolak CATEGORY_IN_USE.
  const [deleting, setDeleting] = useState(null);

  useEffect(() => {
    loadCategories(outletId);
  }, [loadCategories, outletId]);

  const handleSave = async ({ position, ...payload }) => {
    const category = editing?.category ?? null;
    try {
      if (!category) {
        await saveCategory(null, payload);
        toast.success("Kategori ditambahkan.");
      } else {
        const target = orderCategories(categories)[position - 1];
        if (target && target.id !== category.id) {
          await moveCategory(category.id, target.id, payload);
        } else {
          await saveCategory(category.id, payload);
        }
        toast.success("Kategori diperbarui.");
      }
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

  const loading = !error && (status === "idle" || status === "loading");
  const showSkeleton = loading && categories.length === 0;
  const refreshing = status === "loading" && categories.length > 0;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center gap-2 sm:justify-between">
        <label className="min-w-0 flex-1 sm:w-60 sm:flex-none">
          <span className="sr-only">Outlet untuk hitung menu</span>
          <select
            className="select select-sm w-full"
            value={outletId ?? ""}
            onChange={(event) => setOutletId(Number(event.target.value))}
          >
            <option value="" disabled>
              Pilih outlet
            </option>
            {outlets.map((outlet) => (
              <option key={outlet.id} value={outlet.id}>
                {outlet.name}
              </option>
            ))}
          </select>
        </label>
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

      {loading && (
        <p role="status" className="sr-only">
          Memuat kategori…
        </p>
      )}

      <div
        aria-busy={loading}
        className={`overflow-x-auto rounded-box border border-base-300 bg-base-100 ${
          refreshing ? "opacity-60" : ""
        }`}
      >
        <table className="table">
          <thead>
            <tr>
              <th scope="col" className="whitespace-nowrap">No</th>
              <th scope="col" className="whitespace-nowrap">Kategori</th>
              <th scope="col" className="text-left whitespace-nowrap">Jumlah Menu</th>
              <th scope="col" className="text-right whitespace-nowrap">Aksi</th>
            </tr>
          </thead>
          <tbody>
            {showSkeleton && <TableSkeleton columns={4} />}

            {!loading && categories.length === 0 && (
              <tr>
                <td colSpan={4} className="py-6 text-center text-sm text-base-content/50">
                  Belum ada kategori.
                </td>
              </tr>
            )}

            {!showSkeleton && orderCategories(categories).map((category, index) => {
              const busy = pendingId === category.id;
              const Icon = CATEGORY_ICONS[category.icon]?.Icon;
              return (
                <tr key={category.id}>
                  <td className="font-mono text-sm whitespace-nowrap tabular-nums">
                    {index + 1}
                  </td>
                  <td className="whitespace-nowrap">
                    <div className="flex items-center gap-2">
                      {Icon && <Icon aria-hidden="true" size={16} />}
                      <span className="text-sm font-semibold">{category.name}</span>
                    </div>
                  </td>
                  <td className="text-left font-mono text-sm whitespace-nowrap tabular-nums">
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
          categories={categories}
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