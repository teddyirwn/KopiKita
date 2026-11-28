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

// FE-08: reset password via OTP email (2 langkah, BR-09).
export const forgotPassword = async (email) => {
  const { data } = await apiClient.post("/auth/forgot-password", { email });
  return {
    expiresIn: data.data?.expires_in ?? 600,
    resendAfter: data.data?.resend_after ?? 60,
  };
};

export const resetPassword = (payload) =>
  apiClient.post("/auth/reset-password", payload);
