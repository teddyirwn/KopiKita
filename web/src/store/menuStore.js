import { create } from "zustand";
import { getCategories } from "../services/categoryService";
import {
  createMenu,
  deleteMenu,
  getOutletMenus,
  updateMenu,
  updateMenuAvailability,
} from "../services/menuService";
import { applyToggle } from "./menuSelectors";

// FE-04: katalog & stok menu (BR-04) + CRUD master menu admin (BR-05).
// Katalog = satu-satunya sumber daftar menu; polling 5 detik (FR-W02) agar
// toggle barista lain ikut terlihat.
export const useMenuStore = create((set, get) => ({
  outletId: null,
  menus: [],
  categories: [],
  status: "idle",
  error: null,
  pendingMenuId: null,
  timer: null,

  loadCategories: async () => {
    try {
      // selalu segarkan: kategori bisa berubah dari halaman Master Kategori (FE-06)
      set({ categories: await getCategories() });
    } catch {
      // kategori hanya untuk filter/label form; daftar menu tetap jalan
    }
  },

  loadCatalog: async (outletId) => {
    if (!outletId) return;
    // Ganti outlet = buang menu outlet lama, supaya toggle tidak mengenai outlet baru.
    set((state) =>
      state.outletId === outletId
        ? { outletId }
        : { outletId, menus: [], status: "idle", error: null },
    );

    try {
      const { menus } = await getOutletMenus(outletId);
      if (get().outletId !== outletId) return; // balapan saat admin ganti outlet

      set((state) => ({
        // referensi hanya diganti saat payload berubah -> toggle tanpa render ulang
        menus:
          JSON.stringify(menus) === JSON.stringify(state.menus)
            ? state.menus
            : menus,
        status: "ready",
        error: null,
      }));
    } catch (error) {
      set({
        status: "ready",
        error:
          error.response?.data?.error?.message ??
          "Gagal memuat katalog menu outlet.",
      });
    }
  },

  startPolling: (outletId) => {
    get().stopPolling();
    get().loadCatalog(outletId);
    set({
      timer: setInterval(() => get().loadCatalog(outletId), 5000),
    });
  },

  stopPolling: () => {
    const { timer } = get();
    if (timer) clearInterval(timer);
    set({ timer: null });
  },

  // Optimistic: toggle 1-klik tanpa menunggu round-trip; rollback saat gagal.
  toggleAvailability: async (menu) => {
    const outletId = get().outletId;
    const next = !menu.is_available;

    set((state) => ({
      menus: applyToggle(state.menus, menu.id, next),
      pendingMenuId: menu.id,
    }));

    try {
      await updateMenuAvailability(outletId, menu.id, next);
    } catch (error) {
      set((state) => ({ menus: applyToggle(state.menus, menu.id, !next) }));
      throw error;
    } finally {
      set({ pendingMenuId: null });
    }
  },

  // menuId null = buat baru (backend otomatis inisialisasi stok 3 outlet).
  saveMenu: async (menuId, payload) => {
    set({ pendingMenuId: menuId ?? "new" });
    try {
      if (menuId) {
        const updated = await updateMenu(menuId, payload);
        set((state) => ({
          // gabung payload: backend tidak meng-echo is_active maupun stok outlet
          menus: state.menus.map((menu) =>
            menu.id === menuId ? { ...menu, ...updated, ...payload } : menu,
          ),
        }));
        return updated;
      }

      const created = await createMenu(payload);
      await get().loadCatalog(get().outletId);
      return created;
    } finally {
      set({ pendingMenuId: null });
    }
  },

  // Soft delete di backend; baris cukup dibuang dari daftar lokal.
  removeMenu: async (menuId) => {
    set({ pendingMenuId: menuId });
    try {
      await deleteMenu(menuId);
      set((state) => ({
        menus: state.menus.filter((menu) => menu.id !== menuId),
      }));
    } finally {
      set({ pendingMenuId: null });
    }
  },
}));
