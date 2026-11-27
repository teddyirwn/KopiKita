const CODE_CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // 32 karakter, sama dengan backend seeder

// Kode acak 6 karakter (mis. MN-XXXXXX / OUT-XXXXXX); unik dijaga backend.
export const randomCode = (prefix) => {
  // 256 % 32 === 0 -> modulo tanpa bias
  const bytes = crypto.getRandomValues(new Uint8Array(6));
  return `${prefix}${Array.from(bytes, (b) => CODE_CHARS[b % CODE_CHARS.length]).join("")}`;
};
