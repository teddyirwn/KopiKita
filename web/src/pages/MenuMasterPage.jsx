import { useEffect, useState } from "react";
import { Coffee, Pencil, Plus, Trash2 } from "lucide-react";
import toast from "react-hot-toast";
import MenuDeleteDialog from "../components/menu/MenuDeleteDialog";
import MenuFormDialog from "../components/menu/MenuFormDialog";
import { TableSkeleton } from "../components/Skeleton";
import { randomMenuCode, filterMenus } from "../store/menuSelectors";
import OutletPicker from "../components/OutletPicker";
import { useMenuStore } from "../store/menuStore";
import { useOrderStore } from "../store/orderStore";
import { formatRupiah } from "../utils/format";

// Envelope error: 422 validasi menaruh pesan per-field di `details`.
const errorMessage = (error, fallback) => {
  const body = error.response?.data?.error;
  const firstDetail = Object.values(body?.details ?? {})
    .flat()
    .find((value) => typeof value === "string");

  return firstDetail ?? body?.message ?? fallback;
};

// FR-W05 / BR-05: CRUD master menu & kategori (khusus admin, dijaga AdminRoute).
const MenuMasterPage = () => {
  const outletId = useOrderStore((state) => state.outletId);

  const menus = useMenuStore((state) => state.menus);
  const categories = useMenuStore((state) => state.categories);
  const status = useMenuStore((state) => state.status);
  const error = useMenuStore((state) => state.error);
  const pendingMenuId = useMenuStore((state) => state.pendingMenuId);
  const loadCategories = useMenuStore((state) => state.loadCategories);
  const loadCatalog = useMenuStore((state) => state.loadCatalog);
  const saveMenu = useMenuStore((state) => state.saveMenu);
  const removeMenu = useMenuStore((state) => state.removeMenu);

  // null = dialog tertutup; { menu: null } = tambah; { menu } = edit.
  const [editing, setEditing] = useState(null);
  // null = dialog konfirmasi hapus tertutup; { menu } = menu yang akan dihapus.
  const [deleting, setDeleting] = useState(null);
  const [categoryId, setCategoryId] = useState(null);

  const filtered = filterMenus(menus, { query: "", categoryId });

  useEffect(() => {
    if (!outletId) return;
    loadCategories();
    loadCatalog(outletId);
  }, [outletId, loadCategories, loadCatalog]);

  const handleSave = async (payload) => {
    const menuId = editing?.menu?.id ?? null;
    try {
      await saveMenu(menuId, payload);
      toast.success(menuId ? "Menu diperbarui." : "Menu baru ditambahkan.");
      setEditing(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan menu."));
    }
  };

  const handleDelete = async () => {
    const menu = deleting.menu;
    try {
      await removeMenu(menu.id);
      toast.success(`${menu.name} dihapus dari katalog.`);
      setDeleting(null);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menghapus menu."));
      setDeleting(null);
    }
  };

  const loading = !error && (!outletId || status === "idle");
  const showSkeleton = loading && menus.length === 0;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between sm:gap-4">
        <div className="flex min-w-0 flex-col gap-2 sm:flex-none sm:flex-row sm:items-center">
          <div className="min-w-0 sm:w-56 sm:flex-none">
            <OutletPicker />
          </div>

          <label className="min-w-0 sm:w-40 sm:flex-none">
            <span className="sr-only">Filter kategori</span>
            <select
              className="select select-sm w-full"
              value={categoryId ?? ""}
              onChange={(event) =>
                setCategoryId(
                  event.target.value ? Number(event.target.value) : null,
                )
              }
            >
              <option value="">Semua kategori</option>
              {categories.map((category) => (
                <option key={category.id} value={category.id}>
                  {category.name}
                </option>
              ))}
            </select>
          </label>
        </div>
        <button
          type="button"
          className="btn btn-primary btn-sm w-full sm:w-auto"
          onClick={() => setEditing({ menu: null })}
        >
          <Plus aria-hidden="true" size={16} />
          Tambah Menu
        </button>
      </div>

      {error && (
        <p role="alert" className="alert alert-error text-sm">
          {error}
        </p>
      )}

      {loading && (
        <p role="status" className="sr-only">
          Memuat master menu…
        </p>
      )}

      <div
        aria-busy={loading}
        className="overflow-x-auto rounded-box border border-base-300 bg-base-100"
      >
        <table className="table">
          <thead>
            <tr>
              <th scope="col" className="whitespace-nowrap">
                Menu
              </th>
              <th scope="col" className="whitespace-nowrap">
                Kategori
              </th>
              <th scope="col" className="text-right whitespace-nowrap">
                Harga
              </th>
              <th scope="col" className="text-right whitespace-nowrap">
                Aksi
              </th>
            </tr>
          </thead>
          <tbody>
            {showSkeleton && <TableSkeleton columns={4} />}

            {!loading && filtered.length === 0 && (
              <tr>
                <td
                  colSpan={4}
                  className="py-6 text-center text-sm text-base-content/50"
                >
                  Belum ada menu pada katalog.
                </td>
              </tr>
            )}

            {!showSkeleton && filtered.map((menu) => {
              const busy = pendingMenuId === menu.id;

              return (
                <tr key={menu.id}>
                  <td className="whitespace-nowrap">
                    <div className="flex items-center gap-2">
                      {menu.image_url ? (
                        <img
                          src={menu.image_url}
                          alt=""
                          loading="lazy"
                          className="size-8 shrink-0 rounded-field object-cover"
                        />
                      ) : (
                        <span className="flex size-8 shrink-0 items-center justify-center rounded-field bg-base-200 text-base-content/40">
                          <Coffee aria-hidden="true" size={16} />
                        </span>
                      )}
                      <div className="min-w-0">
                        <p className="truncate text-sm font-semibold">
                          {menu.name}
                        </p>
                        <p className="font-mono text-xs text-base-content/50">
                          {menu.code}
                        </p>
                      </div>
                    </div>
                  </td>
                  <td className="text-sm whitespace-nowrap">
                    {menu.category?.name ?? "—"}
                  </td>
                  <td className="text-right font-mono text-sm whitespace-nowrap tabular-nums">
                    {formatRupiah(menu.base_price)}
                  </td>
                  <td className="text-right whitespace-nowrap">
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs"
                      onClick={() => setEditing({ menu })}
                      aria-label={`Edit ${menu.name}`}
                    >
                      <Pencil aria-hidden="true" size={14} />
                    </button>
                    <button
                      type="button"
                      className="btn btn-ghost btn-xs text-error"
                      onClick={() => setDeleting({ menu })}
                      disabled={busy}
                      aria-label={`Hapus ${menu.name}`}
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

      <MenuDeleteDialog
        open={deleting !== null}
        menuName={deleting?.menu.name}
        pending={deleting !== null && pendingMenuId === deleting.menu.id}
        onClose={() => setDeleting(null)}
        onConfirm={handleDelete}
      />

      <MenuFormDialog
        open={editing !== null}
        menu={editing?.menu ?? null}
        defaultCode={randomMenuCode()}
        categories={categories}
        pending={
          editing !== null && pendingMenuId === (editing.menu?.id ?? "new")
        }
        onClose={() => setEditing(null)}
        onSubmit={handleSave}
      />
    </div>
  );
};

export default MenuMasterPage;
