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

// Saran kode menu berikutnya dari pola MN-01 (backend tetap penjaga keunikan).
export const nextCode = (menus = []) => {
  const max = menus.reduce((highest, menu) => {
    const match = /^MN-(\d+)$/.exec(menu.code ?? "");
    return match ? Math.max(highest, Number(match[1])) : highest;
  }, 0);

  return `MN-${String(max + 1).padStart(2, "0")}`;
};
