// Logika murni halaman menu: tanpa dependency agar bisa diuji `node --test`.
// Catatan kontrak: MenuResource tidak mengirim `category_id`, hanya objek `category`.

export const filterMenus = (menus = [], { query = "", categoryId = null } = {}) => {
  const needle = query.trim().toLowerCase();

  return menus.filter((menu) => {
    if (categoryId !== null && menu.category?.id !== categoryId) return false;
    return !needle || menu.name?.toLowerCase().includes(needle);
  });
};

// BR-04: ubah satu baris saja, referensi baris lain tetap (tanpa layout shift).
export const applyToggle = (menus = [], menuId, isAvailable) =>
  menus.map((menu) =>
    menu.id === menuId ? { ...menu, is_available: isAvailable } : menu,
  );

const CODE_CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // 32 karakter, sama dengan backend seeder

// Kode menu acak 6 karakter format MN-XXXXXX; backend tetap penjaga keunikan (BR-05).
export const randomMenuCode = () => {
  // 256 % 32 === 0 -> modulo tanpa bias
  const bytes = crypto.getRandomValues(new Uint8Array(6));
  return `MN-${Array.from(bytes, (b) => CODE_CHARS[b % CODE_CHARS.length]).join("")}`;
};
