import { create } from "zustand";
import { getOutlets, getTodayOrders, updateOrderStatus } from "../services/orderService";
import { useAuthStore } from "./authStore";

export const useOrderStore = create((set, get) => ({
  orders: [],
  outlets: [],
  outletId: null,
  isBarista: false,
  query: "",
  status: "idle",
  error: null,
  newOrderIds: [],
  lastSyncedAt: null,
  pendingOrderId: null,
  pollTimer: null,
  muted: false,

  setQuery: (query) => set({ query }),

  toggleMute: () => set((state) => ({ muted: !state.muted })),

  setOutletId: (outletId) =>
    set({
      outletId,
      orders: [],
      newOrderIds: [],
      pendingOrderId: null,
      status: "idle",
    }),

  acknowledgeNew: () => set({ newOrderIds: [] }),

  initOutlet: async () => {
    const user = useAuthStore.getState().user;
    if (!user) return;

    // Barista terkunci ke outlet penugasannya (RBAC), admin memilih sendiri.
    const isBarista = user.role === "barista";
    set((state) => ({
      isBarista,
      outletId: isBarista ? (user.outlet_id ?? null) : state.outletId,
    }));

    try {
      const outlets = await getOutlets();
      set((state) => ({
        outlets,
        outletId: state.outletId ?? outlets[0]?.id ?? null,
      }));
    } catch {
      // daftar outlet hanya untuk label/switcher admin; antrean tetap jalan
    }
  },

  loadOrders: async () => {
    const { outletId, orders } = get();
    if (!outletId) return;

    try {
      const next = await getTodayOrders(outletId);
      if (get().outletId !== outletId) return; // balapan saat admin ganti outlet

      const known = new Set(orders.map((order) => order.id));
      const newOrderIds = next
        .filter((order) => !known.has(order.id))
        .map((order) => order.id);

      set((state) => ({
        // referensi hanya diganti saat data berubah -> kartu tidak render ulang, tanpa layout shift
        orders:
          JSON.stringify(next) === JSON.stringify(state.orders)
            ? state.orders
            : next,
        // Load pertama/outlet baru = baseline, bukan pesanan baru (hindari beep palsu).
        newOrderIds:
          orders.length === 0 || newOrderIds.length === 0
            ? state.newOrderIds
            : newOrderIds,
        lastSyncedAt: new Date().toISOString(),
        status: "ready",
        error: null,
      }));
    } catch (error) {
      set({
        status: "ready",
        error:
          error.response?.data?.error?.message ?? "Gagal memuat antrean pesanan.",
      });
    }
  },

  startPolling: () => {
    get().stopPolling();
    get().loadOrders();
    set({ pollTimer: setInterval(() => get().loadOrders(), 5000) });
  },

  // FE-03: aksi terkunci (BR-02) + konflik status (BR-01). Sukses maupun gagal
  // selalu menyegarkan antrean supaya kartu basi tidak bisa diklik ulang.
  setOrderStatus: async (orderId, status, cancelReason) => {
    const { outletId } = get();
    set({ pendingOrderId: orderId });
    try {
      const data = await updateOrderStatus(
        orderId,
        outletId,
        status,
        cancelReason,
      );
      await get().loadOrders();
      return { ok: true, message: data.message ?? "Status pesanan diperbarui." };
    } catch (error) {
      await get().loadOrders();
      return {
        ok: false,
        message:
          error.response?.data?.error?.message ??
          "Gagal mengubah status pesanan.",
      };
    } finally {
      set({ pendingOrderId: null });
    }
  },

  stopPolling: () => {
    const { pollTimer } = get();
    if (pollTimer) clearInterval(pollTimer);
    set({ pollTimer: null });
  },
}));
