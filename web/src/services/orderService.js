import { apiClient } from "./apiClient";

export const getOutlets = async () => {
  const { data } = await apiClient.get("/outlets");
  return data.data ?? [];
};

export const getTodayOrders = async (outletId) => {
  const { data } = await apiClient.get(`/admin/outlets/${outletId}/orders`, {
    params: { date: "today" },
  });
  return data.data ?? [];
};

export const updateOrderStatus = async (orderId, status) => {
  const { data } = await apiClient.patch(`/admin/orders/${orderId}/status`, {
    status,
  });
  return data;
};
