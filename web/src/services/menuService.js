import { apiClient } from "./apiClient";

// Satu-satunya endpoint daftar menu (belum ada GET /admin/menus) — sekaligus
// sumber status stok per outlet (BR-04).
export const getOutletMenus = async (outletId, params = {}) => {
  const { data } = await apiClient.get(`/outlets/${outletId}/menus`, { params });
  return data.data ?? { outlet: null, menus: [] };
};

export const getCategories = async () => {
  const { data } = await apiClient.get("/categories");
  return data.data ?? [];
};

export const updateMenuAvailability = async (outletId, menuId, isAvailable) => {
  const { data } = await apiClient.patch(
    `/admin/outlets/${outletId}/menus/${menuId}/availability`,
    { is_available: isAvailable },
  );
  return data.data;
};

export const createMenu = async (payload) => {
  const { data } = await apiClient.post("/admin/menus", payload);
  return data.data;
};

export const updateMenu = async (menuId, payload) => {
  const { data } = await apiClient.put(`/admin/menus/${menuId}`, payload);
  return data.data;
};

export const deleteMenu = (menuId) => apiClient.delete(`/admin/menus/${menuId}`);
