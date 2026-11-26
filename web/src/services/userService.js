import { apiClient } from "./apiClient";

// FE-06: manajemen akun barista & pelanggan (API_SPECS "Manajemen User — Admin").
export const listUsers = async (params = {}) => {
  const { data } = await apiClient.get("/admin/users", { params });
  return { users: data.data ?? [], pagination: data.meta?.pagination ?? null };
};

export const createUser = async (payload) =>
  (await apiClient.post("/admin/users", payload)).data.data;

export const updateUser = async (userId, payload) =>
  (await apiClient.put(`/admin/users/${userId}`, payload)).data.data;

export const deleteUser = (userId) =>
  apiClient.delete(`/admin/users/${userId}`);
