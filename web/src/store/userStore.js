import { create } from "zustand";
import {
  createUser,
  deleteUser,
  listUsers,
  updateUser,
} from "../services/userService";

const INITIAL_FILTERS = { search: "", outletId: "", isActive: "", page: 1 };
let latestRequest = 0;

// FE-06: state halaman Master Pengguna; tab Barista & Pelanggan hanya beda role.
export const useUserStore = create((set, get) => ({
  role: "barista",
  users: [],
  pagination: null,
  filters: INITIAL_FILTERS,
  status: "idle",
  error: null,
  pendingId: null,

  setRole: (role) =>
    set((state) => ({
      role,
      users: [],
      pagination: null,
      filters: { ...state.filters, outletId: "", page: 1 },
    })),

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

  loadUsers: async () => {
    const { role, filters } = get();
    const requestId = ++latestRequest;
    set({ status: "loading", error: null });
    try {
      const { users, pagination } = await listUsers({
        role,
        search: filters.search || undefined,
        outlet_id: filters.outletId || undefined,
        is_active: filters.isActive === "" ? undefined : filters.isActive,
        page: filters.page,
        per_page: 15,
      });
      if (requestId !== latestRequest) return; // respons usang (tab/filter berubah)
      set({ users, pagination, status: "ready" });
    } catch (error) {
      if (requestId !== latestRequest) return;
      set({
        status: "ready",
        error:
          error.response?.data?.error?.message ?? "Gagal memuat daftar pengguna.",
      });
    }
  },

  saveUser: async (userId, payload) => {
    set({ pendingId: userId ?? "new" });
    try {
      const saved = userId
        ? await updateUser(userId, payload)
        : await createUser(payload);
      await get().loadUsers();
      return saved;
    } finally {
      set({ pendingId: null });
    }
  },

  removeUser: async (userId) => {
    set({ pendingId: userId });
    try {
      await deleteUser(userId);
      const { filters, users } = get();
      if (users.length === 1 && filters.page > 1) {
        set({ filters: { ...filters, page: filters.page - 1 } });
      }
      await get().loadUsers();
    } finally {
      set({ pendingId: null });
    }
  },
}));
