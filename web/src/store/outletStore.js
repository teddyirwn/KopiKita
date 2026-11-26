import { create } from "zustand";
import {
  createOutlet,
  deleteOutlet,
  listOutlets,
  updateOutlet,
} from "../services/outletService";

const INITIAL_FILTERS = { search: "", isActive: "", page: 1 };
let latestRequest = 0;

// FE-06: state halaman Master Outlet (pencarian, filter status, paginasi).
export const useOutletStore = create((set, get) => ({
  outlets: [],
  pagination: null,
  filters: INITIAL_FILTERS,
  status: "idle",
  error: null,
  pendingId: null,

  setFilter: (key, value) =>
    set((state) => {
      if (state.filters[key] === value) return state;
      return {
        filters: {
          ...state.filters,
          [key]: value,
          ...(key === "page" ? {} : { page: 1 }),
        },
      };
    }),

  loadOutlets: async () => {
    const { filters } = get();
    const requestId = ++latestRequest;
    set({ status: "loading", error: null });
    try {
      const { outlets, pagination } = await listOutlets({
        search: filters.search || undefined,
        is_active: filters.isActive === "" ? undefined : filters.isActive,
        page: filters.page,
        per_page: 15,
      });
      if (requestId !== latestRequest) return; // respons usang (filter berubah)
      set({ outlets, pagination, status: "ready" });
    } catch (error) {
      if (requestId !== latestRequest) return;
      set({
        status: "ready",
        error:
          error.response?.data?.error?.message ?? "Gagal memuat daftar outlet.",
      });
    }
  },

  saveOutlet: async (outletId, payload) => {
    set({ pendingId: outletId ?? "new" });
    try {
      const saved = outletId
        ? await updateOutlet(outletId, payload)
        : await createOutlet(payload);
      await get().loadOutlets();
      return saved;
    } finally {
      set({ pendingId: null });
    }
  },

  removeOutlet: async (outletId) => {
    set({ pendingId: outletId });
    try {
      await deleteOutlet(outletId);
      const { filters, outlets } = get();
      // baris terakhir di halaman >1: mundur satu halaman setelah dihapus
      if (outlets.length === 1 && filters.page > 1) {
        set({ filters: { ...filters, page: filters.page - 1 } });
      }
      await get().loadOutlets();
    } finally {
      set({ pendingId: null });
    }
  },
}));
