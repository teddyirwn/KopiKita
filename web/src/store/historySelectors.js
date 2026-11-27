// Logika murni halaman riwayat: parsing filter URL, default rentang, mapping ke query API.
export const ALL_STATUSES =
  "MENUNGGU,DIPROSES,SIAP_DIAMBIL,SELESAI,DIBATALKAN";
export const DEFAULT_HISTORY_STATUS = ALL_STATUSES;

export const STATUS_OPTIONS = [
  { value: ALL_STATUSES, label: "Semua status" },
  { value: "MENUNGGU", label: "Menunggu" },
  { value: "DIPROSES", label: "Diproses" },
  { value: "SIAP_DIAMBIL", label: "Siap diambil" },
  { value: "SELESAI", label: "Selesai" },
  { value: "DIBATALKAN", label: "Dibatalkan" },
];

const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

// FR-W06: default tampilan 7 hari terakhir (WIB).
export const historyDefaults = (now = new Date()) => {
  const today = new Date(now.getTime() + WIB_OFFSET_MS).toISOString().slice(0, 10);
  const from = new Date(now.getTime() + WIB_OFFSET_MS - 6 * DAY_MS)
    .toISOString()
    .slice(0, 10);
  return { date_from: from, date_to: today };
};

// Jumlah filter yang berbeda dari default (badge di tombol Filter).
export const countActiveFilters = (filters, now = new Date()) => {
  const defaults = historyDefaults(now);
  return [
    filters.date_from !== defaults.date_from,
    filters.date_to !== defaults.date_to,
    filters.status !== DEFAULT_HISTORY_STATUS,
    Boolean(filters.outlet_id),
  ].filter(Boolean).length;
};

export const parseHistoryFilters = (searchParams, now = new Date()) => {
  const defaults = historyDefaults(now);
  const page = Number(searchParams.get("page"));

  return {
    outlet_id: searchParams.get("outlet_id") ?? "",
    status: searchParams.get("status") || DEFAULT_HISTORY_STATUS,
    date_from: searchParams.get("date_from") || defaults.date_from,
    date_to: searchParams.get("date_to") || defaults.date_to,
    search: searchParams.get("search") ?? "",
    page: Number.isInteger(page) && page > 0 ? page : 1,
  };
};

export const toHistoryQuery = (filters) => {
  const params = new URLSearchParams();
  if (filters.outlet_id) params.set("outlet_id", String(filters.outlet_id));
  if (filters.status && filters.status !== DEFAULT_HISTORY_STATUS) {
    params.set("status", filters.status);
  }
  if (filters.date_from) params.set("date_from", filters.date_from);
  if (filters.date_to) params.set("date_to", filters.date_to);
  if (filters.search?.trim()) params.set("search", filters.search.trim());
  if (filters.page > 1) params.set("page", String(filters.page));
  return params;
};

// Barista tidak mengirim outlet_id: backend mengunci ke outlet token.
export const buildHistoryParams = (filters, isBarista) => {
  const params = {
    status: filters.status || DEFAULT_HISTORY_STATUS,
    date_from: filters.date_from || undefined,
    date_to: filters.date_to || undefined,
    search: filters.search?.trim() || undefined,
    page: filters.page,
    per_page: 15,
  };
  if (!isBarista && filters.outlet_id) params.outlet_id = Number(filters.outlet_id);
  return params;
};
