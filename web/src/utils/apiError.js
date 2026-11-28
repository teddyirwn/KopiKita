// FE-08: bentuk error API (bootstrap/app.php backend) dipakai bersama halaman profil & lupa password.
const apiError = (error) => error?.response?.data?.error;

// 422 VALIDATION_ERROR: `details` berisi map field -> array pesan.
export const fieldErrors = (error) => {
  const details = apiError(error)?.details;
  return details?.fields ?? details ?? {};
};

export const errorMessage = (error, fallback = "Terjadi kesalahan.") =>
  apiError(error)?.message ?? error?.message ?? fallback;

// Backend asli mengirim array pesan; mock mengirim string. Ambil satu pesan saja.
export const firstError = (value) =>
  Array.isArray(value) ? value[0] : value;

// 429 TOO_MANY_REQUESTS: `details.retry_after_seconds` (fallback header Retry-After).
export const retryAfterSeconds = (error) => {
  const seconds =
    apiError(error)?.details?.retry_after_seconds ??
    error?.response?.headers?.["retry-after"];
  return Math.max(0, Number(seconds) || 0);
};

export const isValidationError = (error) =>
  error?.response?.status === 422 &&
  apiError(error)?.code === "VALIDATION_ERROR";
