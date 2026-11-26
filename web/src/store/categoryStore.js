import { create } from "zustand";
import {
  createCategory,
  deleteCategory,
  getCategories,
  updateCategory,
} from "../services/categoryService";
import { getOutletMenus } from "../services/menuService";

let latestRequest = 0;

// FE-06: kategori + jumlah menu per kategori (dihitung dari katalog outlet aktif).
export const useCategoryStore = create((set, get) => ({
  categories: [],
  outletId: null,
  status: "idle",
  error: null,
  pendingId: null,

  loadCategories: async (outletId = get().outletId) => {
    const requestId = ++latestRequest;
    set({ status: "loading", error: null, outletId });
    try {
      const [categories, catalog] = await Promise.all([
        getCategories(),
        outletId ? getOutletMenus(outletId) : { menus: [] },
      ]);
      if (requestId !== latestRequest) return; // respons usang (outlet berubah)
      const counts = {};
      for (const menu of catalog.menus ?? []) {
        const categoryId = menu.category?.id;
        if (categoryId) counts[categoryId] = (counts[categoryId] ?? 0) + 1;
      }
      set({
        categories: categories.map((category) => ({
          ...category,
          menu_count: counts[category.id] ?? 0,
        })),
        status: "ready",
      });
    } catch (error) {
      if (requestId !== latestRequest) return;
      set({
        status: "ready",
        error:
          error.response?.data?.error?.message ?? "Gagal memuat kategori.",
      });
    }
  },

  saveCategory: async (categoryId, payload) => {
    set({ pendingId: categoryId ?? "new" });
    try {
      const saved = categoryId
        ? await updateCategory(categoryId, payload)
        : await createCategory(payload);
      await get().loadCategories();
      return saved;
    } finally {
      set({ pendingId: null });
    }
  },

  // Tukar sort_order dua kategori + simpan perubahan field sumber sekaligus.
  // shortcut: dua PUT tidak atomik; bila PUT kedua gagal, urutan pulih saat dicoba ulang.
  moveCategory: async (categoryId, targetId, payload) => {
    const { categories } = get();
    const source = categories.find((category) => category.id === categoryId);
    const target = categories.find((category) => category.id === targetId);

    set({ pendingId: categoryId });
    try {
      await updateCategory(categoryId, {
        ...payload,
        sort_order: target.sort_order,
      });
      await updateCategory(targetId, { sort_order: source.sort_order });
      await get().loadCategories();
    } finally {
      set({ pendingId: null });
    }
  },

  removeCategory: async (categoryId) => {
    set({ pendingId: categoryId });
    try {
      await deleteCategory(categoryId);
      await get().loadCategories();
    } finally {
      set({ pendingId: null });
    }
  },
}));
