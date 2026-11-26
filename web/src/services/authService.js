import { apiClient } from "./apiClient";

export const parseLoginResponse = ({ token, user } = {}) => {
  if (!token || !user) throw new Error("Respons login tidak valid.");
  if (user.role === "customer")
    throw new Error("Akun pelanggan tidak dapat masuk di dashboard staf.");

  return { token, user };
};

export const login = async (credentials) => {
  const { data } = await apiClient.post("/auth/login", credentials);
  return parseLoginResponse(data.data);
};

export const logout = () => apiClient.post("/auth/logout");
