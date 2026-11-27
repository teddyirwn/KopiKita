import { apiClient } from "./apiClient";

// FE-06: kategori dibaca dari endpoint publik, CRUD lewat /admin/categories.
export const getCategories = async () => {
  const { data } = await apiClient.get("/categories");
  return data.data ?? [];
};

export const createCategory = async (payload) =>
  (await apiClient.post("/admin/categories", payload)).data.data;

export const updateCategory = async (categoryId, payload) =>
  (await apiClient.put(`/admin/categories/${categoryId}`, payload)).data.data;

export const deleteCategory = (categoryId) =>
  apiClient.delete(`/admin/categories/${categoryId}`);
