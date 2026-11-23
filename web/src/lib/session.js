export function parseLoginResponse({ token, user } = {}) {
  if (!token || !user) throw new Error("Respons login tidak valid.");
  if (user.role === "customer")
    throw new Error("Akun pelanggan tidak dapat masuk di dashboard staf.");

  return { token, user };
}
