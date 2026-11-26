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
