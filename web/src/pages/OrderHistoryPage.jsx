import { useCallback, useEffect, useMemo, useState } from "react";
import { Filter, Search } from "lucide-react";
import { useSearchParams } from "react-router-dom";
import OrderDetailDialog from "../components/history/OrderDetailDialog";
import OrderFilterDialog from "../components/history/OrderFilterDialog";
import Pagination from "../components/Pagination";
import { TableSkeleton } from "../components/Skeleton";
import { useAuthStore } from "../store/authStore";
import {
  buildHistoryParams,
  countActiveFilters,
  parseHistoryFilters,
  toHistoryQuery,
} from "../store/historySelectors";
import { useHistoryStore } from "../store/historyStore";
import { useOrderStore } from "../store/orderStore";
import { formatDate, formatRupiah } from "../utils/format";
import { STATUS_BADGE, STATUS_LABEL } from "../utils/orderStatus";

// FE-07 / FR-W06: riwayat pesanan read-only; filter disimpan di query string URL.
const OrderHistoryPage = () => {
  const [searchParams, setSearchParams] = useSearchParams();
  const filters = useMemo(() => parseHistoryFilters(searchParams), [searchParams]);

  const isBarista = useAuthStore((state) => state.user?.role === "barista");
  const outlets = useOrderStore((state) => state.outlets);
  const orders = useHistoryStore((state) => state.orders);
  const pagination = useHistoryStore((state) => state.pagination);
  const status = useHistoryStore((state) => state.status);
  const error = useHistoryStore((state) => state.error);
  const loadHistory = useHistoryStore((state) => state.loadHistory);

  const [query, setQuery] = useState(filters.search);
  const [syncedSearch, setSyncedSearch] = useState(filters.search);
  const [selectedId, setSelectedId] = useState(null);
  const [filterOpen, setFilterOpen] = useState(false);
  const activeFilterCount = countActiveFilters(filters);

  // Sinkronkan input saat URL berubah dari luar (mis. tombol back browser).
  if (syncedSearch !== filters.search) {
    setSyncedSearch(filters.search);
    setQuery(filters.search);
  }

  const updateFilters = useCallback(
    (patch) => {
      const next = { ...parseHistoryFilters(searchParams), ...patch };
      if (!("page" in patch)) next.page = 1;
      if (next.date_from > next.date_to) {
        if ("date_from" in patch) next.date_to = next.date_from;
        else next.date_from = next.date_to;
      }
      setSearchParams(toHistoryQuery(next), { replace: true });
    },
    [searchParams, setSearchParams],
  );

  // Debounce 400 ms agar setiap ketikan tidak memanggil API.
  useEffect(() => {
    const timer = setTimeout(() => {
      if (query.trim() === filters.search) return;
      updateFilters({ search: query });
    }, 400);
    return () => clearTimeout(timer);
  }, [query, filters.search, updateFilters]);

  useEffect(() => {
    loadHistory(buildHistoryParams(filters, isBarista));
  }, [filters, isBarista, loadHistory]);

  const resetFilters = () => {
    setQuery("");
    setSearchParams(new URLSearchParams(), { replace: true });
  };

  const loading = !error && (status === "idle" || status === "loading");
  const showSkeleton = loading && orders.length === 0;
  const refreshing = status === "loading" && orders.length > 0;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-end gap-2 sm:justify-between">
        <div className="relative min-w-0 flex-1 sm:max-w-80">
          <Search
            aria-hidden="true"
            size={16}
            className="pointer-events-none absolute top-1/2 left-3 -translate-y-1/2 text-base-content/50"
          />
          <input
            type="search"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            placeholder="Cari kode pengambilan / nama / nomor HP"
            aria-label="Cari kode pengambilan, nama, atau nomor HP pelanggan"
            className="input input-sm w-full"
          />
        </div>

        <div className="flex gap-2">
          <button
            type="button"
            className="btn btn-primary btn-sm relative"
            onClick={() => setFilterOpen(true)}
          >
            <Filter aria-hidden="true" size={16} />
            Filter
            {activeFilterCount > 0 && (
              <span className="absolute -top-1.5 -right-1.5 grid h-5 min-w-5 place-items-center rounded-full bg-base-100 px-1 font-mono text-[10px] font-bold text-base-content tabular-nums">
                {activeFilterCount}
              </span>
            )}
          </button>

          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={resetFilters}
          >
            Reset
          </button>
        </div>
      </div>

      {error && (
        <p role="alert" className="alert alert-error text-sm">
          {error}
        </p>
      )}

      {loading && (
        <p role="status" className="sr-only">
          Memuat riwayat pesanan…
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
              <th scope="col">Kode</th>
              <th scope="col">Tanggal Ambil</th>
              <th scope="col">Outlet</th>
              <th scope="col">Pelanggan</th>
              <th scope="col">Total</th>
              <th scope="col">Status</th>
            </tr>
          </thead>
          <tbody>
            {showSkeleton && <TableSkeleton columns={6} />}

            {!loading && orders.length === 0 && (
              <tr>
                <td
                  colSpan={6}
                  className="py-6 text-center text-sm text-base-content/50"
                >
                  Tidak ada pesanan yang cocok dengan filter.
                </td>
              </tr>
            )}

            {!showSkeleton && orders.map((order) => (
              <tr
                key={order.id}
                tabIndex={0}
                onClick={() => setSelectedId(order.id)}
                onKeyDown={(event) => {
                  if (event.key === "Enter" || event.key === " ") {
                    event.preventDefault();
                    setSelectedId(order.id);
                  }
                }}
                aria-label={`Lihat detail pesanan ${order.pickup_code}`}
                className="cursor-pointer hover:bg-base-200 focus:bg-base-200 focus:outline-none"
              >
                <td className="font-mono font-bold tracking-[0.14em]">
                  {order.pickup_code}
                </td>
                <td className="text-sm">{formatDate(order.pickup_date)}</td>
                <td className="text-sm">{order.outlet?.name ?? "—"}</td>
                <td>
                  <p className="text-sm font-semibold">
                    {order.customer?.name ?? "—"}
                  </p>
                  {order.customer?.phone_number && (
                    <p className="font-mono text-xs text-base-content/50">
                      {order.customer.phone_number}
                    </p>
                  )}
                </td>
                <td className="font-mono text-sm tabular-nums">
                  {formatRupiah(order.total_amount)}
                </td>
                <td>
                  <span
                    className={`badge badge-sm font-semibold ${
                      STATUS_BADGE[order.status] ?? "badge-ghost"
                    }`}
                  >
                    {STATUS_LABEL[order.status] ?? order.status}
                  </span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <Pagination
        pagination={pagination}
        onPage={(page) => updateFilters({ page })}
      />

      {selectedId && (
        <OrderDetailDialog
          orderId={selectedId}
          onClose={() => setSelectedId(null)}
        />
      )}

      {filterOpen && (
        <OrderFilterDialog
          filters={filters}
          outlets={outlets}
          isBarista={isBarista}
          onApply={updateFilters}
          onClose={() => setFilterOpen(false)}
        />
      )}
    </div>
  );
};

export default OrderHistoryPage;
