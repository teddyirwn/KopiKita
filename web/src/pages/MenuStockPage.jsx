import { useEffect, useMemo, useState } from "react";
import { Coffee, LoaderCircle, Search } from "lucide-react";
import toast from "react-hot-toast";
import { filterMenus } from "../store/menuSelectors";
import OutletPicker from "../components/OutletPicker";
import { useMenuStore } from "../store/menuStore";
import { useOrderStore } from "../store/orderStore";
import { formatRupiah } from "../utils/format";

// FR-W04 / BR-04: toggle 1-klik Tersedia/Habis per menu untuk outlet aktif.
const MenuStockPage = () => {
  const outletId = useOrderStore((state) => state.outletId);

  const menus = useMenuStore((state) => state.menus);
  const categories = useMenuStore((state) => state.categories);
  const status = useMenuStore((state) => state.status);
  const error = useMenuStore((state) => state.error);
  const pendingMenuId = useMenuStore((state) => state.pendingMenuId);
  const loadCategories = useMenuStore((state) => state.loadCategories);
  const startPolling = useMenuStore((state) => state.startPolling);
  const stopPolling = useMenuStore((state) => state.stopPolling);
  const toggleAvailability = useMenuStore((state) => state.toggleAvailability);

  const [query, setQuery] = useState("");
  const [categoryId, setCategoryId] = useState(null);

  useEffect(() => {
    if (!outletId) return;
    loadCategories();
    startPolling(outletId);
    return stopPolling;
  }, [outletId, loadCategories, startPolling, stopPolling]);

  const filtered = useMemo(
    () => filterMenus(menus, { query, categoryId }),
    [menus, query, categoryId],
  );

  const handleToggle = async (menu) => {
    try {
      await toggleAvailability(menu);
      toast.success(
        `${menu.name} ditandai ${menu.is_available ? "habis" : "tersedia"}.`,
      );
    } catch (err) {
      toast.error(
        err.response?.data?.error?.message ?? "Gagal mengubah status stok.",
      );
    }
  };

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap flex-col justify-between sm:flex-row items-center gap-2">
        <div className="flex w-full flex-col gap-2 sm:w-auto sm:flex-row sm:items-center">
          <div className="min-w-0 flex-1 sm:w-56 sm:flex-none">
            <OutletPicker />
          </div>

          <label className="min-w-0 flex-1 sm:w-40 sm:flex-none">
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

        <div className="relative w-full sm:w-[320px]">
          <Search
            aria-hidden="true"
            size={16}
            className="pointer-events-none absolute top-1/2 left-3 -translate-y-1/2 text-base-content/50"
          />
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Cari nama menu"
            aria-label="Cari nama menu"
            className="input input-sm w-full"
          />
        </div>
      </div>

      {error && (
        <div role="alert" className="flex items-center gap-2">
          <p className="alert alert-error flex-1 text-sm">{error}</p>
          <button
            type="button"
            onClick={() => startPolling(outletId)}
            className="btn btn-sm"
          >
            Coba lagi
          </button>
        </div>
      )}

      {!outletId && !error && (
        <p className="alert alert-warning text-sm">Memuat data outlet…</p>
      )}

      {outletId && status === "idle" && !error && (
        <p className="text-sm text-base-content/60">Memuat katalog menu…</p>
      )}

      {outletId && status !== "idle" && !error && filtered.length === 0 && (
        <p className="alert text-sm">Tidak ada menu yang cocok.</p>
      )}

      <ul className="grid min-w-0 grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-3">
        {filtered.map((menu) => {
          const busy = pendingMenuId === menu.id;

          return (
            <li
              key={menu.id}
              className={`flex min-w-0 items-center gap-3 rounded-box border border-base-300 bg-base-100 p-3 ${
                menu.is_available ? "" : "opacity-60"
              }`}
            >
              {menu.image_url ? (
                <img
                  src={menu.image_url}
                  alt=""
                  loading="lazy"
                  className="size-12 shrink-0 rounded-field object-cover"
                />
              ) : (
                <span className="flex size-12 shrink-0 items-center justify-center rounded-field bg-base-200 text-base-content/40">
                  <Coffee aria-hidden="true" size={20} />
                </span>
              )}

              <div className="min-w-0 flex-1">
                <p className="truncate text-sm font-semibold">{menu.name}</p>
                <p className="text-xs text-base-content/60">
                  {menu.category?.name} ·{" "}
                  <span className="tabular-nums">
                    {formatRupiah(menu.base_price)}
                  </span>
                </p>
              </div>

              <div className="flex shrink-0 items-center gap-2">
                <span
                  className={`hidden text-xs font-semibold sm:inline ${
                    menu.is_available ? "text-success" : "text-base-content/60"
                  }`}
                >
                  {menu.is_available ? "Tersedia" : "Habis"}
                </span>
                <input
                  type="checkbox"
                  className="toggle toggle-sm toggle-success"
                  checked={menu.is_available}
                  disabled={busy}
                  aria-busy={busy}
                  aria-label={`Tandai ${menu.name} ${
                    menu.is_available ? "habis" : "tersedia"
                  }`}
                  onChange={() => handleToggle(menu)}
                />
                {busy && (
                  <LoaderCircle
                    aria-hidden="true"
                    size={14}
                    className="animate-spin text-base-content/50"
                  />
                )}
              </div>
            </li>
          );
        })}
      </ul>
    </div>
  );
};

export default MenuStockPage;
