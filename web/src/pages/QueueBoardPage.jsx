import { useEffect, useMemo, useState } from "react";
import { History, LayoutGrid, Search } from "lucide-react";
import toast from "react-hot-toast";
import OrderColumn from "../components/queue/OrderColumn";
import OutletPicker from "../components/OutletPicker";
import { useOrderStore } from "../store/orderStore";
import { filterOrders, groupOrders } from "../store/orderSelectors";

// Notifikasi pesanan baru (FR-W02) — Web Audio, tanpa file audio/dependency.
const beep = () => {
  const AudioContextClass = window.AudioContext ?? window.webkitAudioContext;
  if (!AudioContextClass) return;

  const context = new AudioContextClass();
  const oscillator = context.createOscillator();
  const gain = context.createGain();
  oscillator.type = "sine";
  oscillator.frequency.value = 880;
  gain.gain.value = 0.05;
  oscillator.connect(gain).connect(context.destination);
  oscillator.start();
  oscillator.stop(context.currentTime + 0.18);
  oscillator.onended = () => context.close();
};

const QueueBoardPage = () => {
  const orders = useOrderStore((state) => state.orders);
  const outletId = useOrderStore((state) => state.outletId);
  const isBarista = useOrderStore((state) => state.isBarista);
  const query = useOrderStore((state) => state.query);
  const status = useOrderStore((state) => state.status);
  const error = useOrderStore((state) => state.error);
  const newOrderIds = useOrderStore((state) => state.newOrderIds);
  const muted = useOrderStore((state) => state.muted);
  const startPolling = useOrderStore((state) => state.startPolling);
  const stopPolling = useOrderStore((state) => state.stopPolling);
  const setQuery = useOrderStore((state) => state.setQuery);
  const acknowledgeNew = useOrderStore((state) => state.acknowledgeNew);

  const [view, setView] = useState("queue");

  useEffect(() => {
    if (!outletId) return;
    startPolling();
    return stopPolling;
  }, [outletId, startPolling, stopPolling]);

  useEffect(() => {
    if (newOrderIds.length === 0) return;
    if (!muted) beep();
    toast.success(`${newOrderIds.length} pesanan baru masuk.`);
    acknowledgeNew();
  }, [newOrderIds, muted, acknowledgeNew]);

  const groups = useMemo(
    () => groupOrders(filterOrders(orders, query)),
    [orders, query],
  );

  const loadingQueue = Boolean(outletId) && status === "idle" && !error;
  const loadingOutlets = !outletId && !isBarista && !error;
  const loading = loadingQueue || loadingOutlets;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div role="tablist" className="tabs tabs-box w-full shrink-0 sm:w-auto">
          <button
            type="button"
            role="tab"
            aria-selected={view === "queue"}
            onClick={() => setView("queue")}
            className={`tab flex-1 gap-1.5 sm:flex-none ${view === "queue" ? "tab-active" : ""}`}
          >
            <LayoutGrid aria-hidden="true" size={14} />
            Antrean
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={view === "history"}
            onClick={() => setView("history")}
            className={`tab flex-1 gap-1.5 sm:flex-none ${view === "history" ? "tab-active" : ""}`}
          >
            <History aria-hidden="true" size={14} />
            Riwayat Hari Ini
          </button>
        </div>

        <div className="flex w-full flex-col gap-2 sm:min-w-0 sm:flex-1 sm:flex-row sm:items-center lg:justify-end">
          <div className="relative w-full sm:min-w-0 sm:max-w-64 sm:flex-1">
            <Search
              aria-hidden="true"
              size={16}
              className="pointer-events-none absolute top-1/2 left-3 -translate-y-1/2 text-base-content/50"
            />
            <input
              type="search"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              placeholder="Cari kode pengambilan / nama"
              aria-label="Cari kode pengambilan atau nama pelanggan"
              className="input w-full"
            />
          </div>

          <div className="w-full shrink-0 sm:w-60">
            <OutletPicker size="md" />
          </div>
        </div>
      </div>

      {error && (
        <p role="alert" className="alert alert-error text-sm">
          {error}
        </p>
      )}

      {!outletId && !error && isBarista && (
        <p className="alert alert-warning text-sm">
          Akun barista ini belum ditugaskan ke outlet. Hubungi admin.
        </p>
      )}

      {loading && (
        <p role="status" className="sr-only">
          Memuat antrean…
        </p>
      )}

      {view === "queue" ? (
        <div className="grid flex-1 items-start gap-4 lg:grid-cols-3">
          <OrderColumn
            title="Menunggu"
            badge="badge-warning"
            orders={groups.menunggu}
            loading={loading}
            emptyText="Belum ada pesanan masuk."
          />
          <OrderColumn
            title="Diproses"
            badge="badge-secondary"
            orders={groups.diproses}
            loading={loading}
          />
          <OrderColumn
            title="Siap Diambil"
            badge="badge-success"
            orders={groups.siapDiambil}
            loading={loading}
          />
        </div>
      ) : (
        <OrderColumn
          title="Riwayat Hari Ini"
          badge="badge-neutral"
          orders={groups.history}
          loading={loading}
          emptyText="Belum ada riwayat hari ini."
        />
      )}
    </div>
  );
};

export default QueueBoardPage;
