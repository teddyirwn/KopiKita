import { create } from "zustand";
import { getOrderDetail, getOrderHistory } from "../services/orderService";

let latestHistory = 0;
let latestDetail = 0;

// FE-07: data riwayat & detail; filter sendiri disimpan di query string URL.
export const useHistoryStore = create((set) => ({
  orders: [],
  pagination: null,
  status: "idle",
  error: null,
  detail: null,
  detailStatus: "idle",
  detailError: null,

  loadHistory: async (params) => {
    const requestId = ++latestHistory;
    set({ status: "loading", error: null });
    try {
      const { orders, pagination } = await getOrderHistory(params);
      if (requestId !== latestHistory) return; // respons usang (filter berubah)
      set({ orders, pagination, status: "ready" });
    } catch (error) {
      if (requestId !== latestHistory) return;
      set({
        orders: [],
        pagination: null,
        status: "ready",
        error:
          error.response?.data?.error?.message ??
          "Gagal memuat riwayat pesanan.",
      });
    }
  },

  loadDetail: async (orderId) => {
    const requestId = ++latestDetail;
    set({ detail: null, detailStatus: "loading", detailError: null });
    try {
      const detail = await getOrderDetail(orderId);
      if (requestId !== latestDetail) return;
      set({ detail, detailStatus: "ready" });
    } catch (error) {
      if (requestId !== latestDetail) return;
      set({
        detailStatus: "ready",
        detailError:
          error.response?.data?.error?.message ?? "Gagal memuat detail pesanan.",
      });
    }
  },

  clearDetail: () => {
    latestDetail += 1; // abaikan respons yang masih terbang setelah dialog ditutup
    set({ detail: null, detailStatus: "idle", detailError: null });
  },
}));
