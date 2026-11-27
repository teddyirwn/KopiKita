import { apiClient } from "./apiClient";

// Antrean menampilkan semua status (termasuk riwayat); backend default hanya status aktif.
const QUEUE_STATUSES = "MENUNGGU,DIPROSES,SIAP_DIAMBIL,SELESAI,DIBATALKAN";

export const getOutlets = async () => {
  const { data } = await apiClient.get("/outlets");
  return data.data ?? [];
};

export const getTodayOrders = async (outletId) => {
  const { data } = await apiClient.get(`/admin/outlets/${outletId}/orders`, {
    params: { status: QUEUE_STATUSES, date: "today" },
  });
  return data.data ?? [];
};

export const updateOrderStatus = async (
  orderId,
  outletId,
  status,
  cancelReason,
) => {
  const { data } = await apiClient.patch(
    `/admin/outlets/${outletId}/orders/${orderId}/status`,
    { status, ...(cancelReason ? { cancel_reason: cancelReason } : {}) },
  );
  return data;
};

// FE-07: riwayat pesanan lintas waktu (barista: outlet sendiri, admin: semua outlet).
export const getOrderHistory = async (params = {}) => {
  const { data } = await apiClient.get("/admin/orders/history", { params });
  return { orders: data.data ?? [], pagination: data.meta?.pagination ?? null };
};

export const getOrderDetail = async (orderId) =>
  (await apiClient.get(`/admin/orders/${orderId}`)).data.data;
