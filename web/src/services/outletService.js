import { apiClient } from "./apiClient";

// FE-06: manajemen outlet admin (API_SPECS "Manajemen Outlet — Admin").
export const listOutlets = async (params = {}) => {
  const { data } = await apiClient.get("/admin/outlets", { params });
  return { outlets: data.data ?? [], pagination: data.meta?.pagination ?? null };
};

export const createOutlet = async (payload) =>
  (await apiClient.post("/admin/outlets", payload)).data.data;

export const updateOutlet = async (outletId, payload) =>
  (await apiClient.put(`/admin/outlets/${outletId}`, payload)).data.data;

export const deleteOutlet = (outletId) =>
  apiClient.delete(`/admin/outlets/${outletId}`);
