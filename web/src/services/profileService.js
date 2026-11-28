import { apiClient } from "./apiClient";

// FE-08: pengaturan akun staf (API_SPECS "Pengaturan Akun (Semua Role)").
export const updateProfile = async (payload) =>
  (await apiClient.put("/profile", payload)).data.data;

export const uploadProfilePhoto = async (file) => {
  const form = new FormData();
  form.append("photo", file);
  // FormData: biarkan axios menentukan boundary multipart sendiri.
  return (await apiClient.post("/profile/photo", form)).data.data;
};

export const deleteProfilePhoto = async () =>
  (await apiClient.delete("/profile/photo")).data.data;

export const changePassword = (payload) =>
  apiClient.put("/profile/password", payload);
