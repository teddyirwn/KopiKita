// Logika murni papan antrean: tanpa dependency agar bisa diuji `node --test` tanpa DOM.

const ACTIVE_COLUMNS = {
  MENUNGGU: "menunggu",
  DIPROSES: "diproses",
  SIAP_DIAMBIL: "siapDiambil",
};

// FR-W02: 3 kolom aktif (FIFO) + riwayat hari ini (terbaru dulu).
export const groupOrders = (orders = []) => {
  const groups = { menunggu: [], diproses: [], siapDiambil: [], history: [] };

  [...orders]
    .sort((a, b) => new Date(a.created_at) - new Date(b.created_at))
    .forEach((order) => {
      const column = ACTIVE_COLUMNS[order.status];
      if (column) groups[column].push(order);
    });

  groups.history = orders
    .filter((order) => !ACTIVE_COLUMNS[order.status])
    .sort((a, b) => new Date(b.created_at) - new Date(a.created_at));

  return groups;
};

export const filterOrders = (orders = [], query = "") => {
  const needle = query.trim().toUpperCase();
  if (!needle) return orders;

  return orders.filter(
    (order) =>
      order.pickup_code?.toUpperCase().includes(needle) ||
      order.customer?.name?.toUpperCase().includes(needle),
  );
};

export const formatRupiah = (value = 0) =>
  new Intl.NumberFormat("id-ID", {
    style: "currency",
    currency: "IDR",
    maximumFractionDigits: 0,
  }).format(value);

export const formatClock = (iso) =>
  iso
    ? new Intl.DateTimeFormat("id-ID", {
        hour: "2-digit",
        minute: "2-digit",
        second: "2-digit",
        hour12: false,
        timeZone: "Asia/Jakarta",
      }).format(new Date(iso))
    : "—";
