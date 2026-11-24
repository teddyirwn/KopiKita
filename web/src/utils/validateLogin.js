const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function validateLogin({ email, password }) {
  const errors = {};
  const trimmedEmail = email.trim();

  if (!trimmedEmail) errors.email = "Email wajib diisi.";
  else if (!EMAIL_RE.test(trimmedEmail)) errors.email = "Format email tidak valid.";

  if (!password) errors.password = "Kata sandi wajib diisi.";

  return errors;
}
