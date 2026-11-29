import { useCallback, useEffect } from "react";
import { X } from "lucide-react";
import Skeleton from "../Skeleton";
import { useHistoryStore } from "../../store/historyStore";
import { formatDate, formatDateTime, formatRupiah } from "../../utils/format";
import { STATUS_BADGE, STATUS_LABEL } from "../../utils/orderStatus";

// FE-07: detail pesanan read-only (snapshot harga BR-05 + jejak status).
const OrderDetailDialog = ({ orderId, onClose }) => {
  const detail = useHistoryStore((state) => state.detail);
  const status = useHistoryStore((state) => state.detailStatus);
  const error = useHistoryStore((state) => state.detailError);
  const loadDetail = useHistoryStore((state) => state.loadDetail);
  const clearDetail = useHistoryStore((state) => state.clearDetail);

  useEffect(() => {
    loadDetail(orderId);
  }, [orderId, loadDetail]);

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const handleClose = () => {
    clearDetail();
    onClose();
  };

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="order-detail-title"
      onClose={handleClose}
      onClick={(event) => {
        if (event.target === event.currentTarget) handleClose();
      }}
    >
      <div className="modal-box max-w-2xl">
        <div className="flex items-start justify-between gap-3">
          <h2
            id="order-detail-title"
            className="flex flex-wrap items-center gap-2 font-display text-xl font-semibold"
          >
            {detail ? (
              <>
                <span className="font-mono tracking-[0.14em]">
                  {detail.pickup_code}
                </span>
                <span
                  className={`badge badge-sm font-semibold ${
                    STATUS_BADGE[detail.status] ?? "badge-ghost"
                  }`}
                >
                  {STATUS_LABEL[detail.status] ?? detail.status}
                </span>
              </>
            ) : (
              "Detail Pesanan"
            )}
          </h2>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={handleClose}
            aria-label="Tutup detail pesanan"
          >
            <X aria-hidden="true" size={18} />
          </button>
        </div>

        {status === "loading" && (
          <div className="mt-4 space-y-4" aria-busy="true">
            <p role="status" className="sr-only">
              Memuat detail pesanan…
            </p>
            <dl className="grid gap-2 text-sm sm:grid-cols-2">
              {Array.from({ length: 4 }, (_, index) => (
                <div key={index}>
                  <Skeleton className="h-3 w-24" />
                  <Skeleton className="mt-1 h-4 w-32" />
                </div>
              ))}
            </dl>
            <div className="divide-y divide-base-200 rounded-box border border-base-300">
              {Array.from({ length: 3 }, (_, index) => (
                <div
                  key={index}
                  className="flex items-center justify-between gap-2 px-3 py-2"
                >
                  <Skeleton className="h-4 w-40" />
                  <Skeleton className="h-4 w-16" />
                </div>
              ))}
            </div>
            <div className="flex justify-between border-t border-base-300 pt-2">
              <Skeleton className="h-4 w-12" />
              <Skeleton className="h-4 w-20" />
            </div>
          </div>
        )}

        {error && (
          <p role="alert" className="alert alert-error mt-4 text-sm">
            {error}
          </p>
        )}

        {detail && (
          <div className="mt-4 space-y-4">
            <dl className="grid gap-2 text-sm sm:grid-cols-2">
              <div>
                <dt className="text-base-content/50">Tanggal ambil</dt>
                <dd className="font-semibold">{formatDate(detail.pickup_date)}</dd>
              </div>
              <div>
                <dt className="text-base-content/50">Dibuat</dt>
                <dd className="font-semibold">{formatDateTime(detail.created_at)}</dd>
              </div>
              {detail.outlet && (
                <div>
                  <dt className="text-base-content/50">Outlet</dt>
                  <dd className="font-semibold">{detail.outlet.name}</dd>
                </div>
              )}
              {detail.customer && (
                <div>
                  <dt className="text-base-content/50">Pelanggan</dt>
                  <dd className="font-semibold">
                    {detail.customer.name}
                    {detail.customer.phone_number && (
                      <span className="ml-2 font-mono text-xs text-base-content/50">
                        {detail.customer.phone_number}
                      </span>
                    )}
                  </dd>
                </div>
              )}
            </dl>

            <section aria-label="Item pesanan">
              <h3 className="mb-1 text-sm font-semibold">Item</h3>
              <ul className="divide-y divide-base-200 rounded-box border border-base-300">
                {detail.items?.map((item) => (
                  <li
                    key={item.menu_id}
                    className="flex items-center justify-between gap-2 px-3 py-2 text-sm"
                  >
                    <span>
                      {item.menu_name} × {item.quantity}
                      <span className="ml-2 font-mono text-xs text-base-content/50">
                        @ {formatRupiah(item.unit_price)}
                      </span>
                    </span>
                    <span className="font-mono text-sm tabular-nums">
                      {formatRupiah(item.subtotal)}
                    </span>
                  </li>
                ))}
              </ul>
              <p className="mt-2 flex justify-between border-t border-base-300 pt-2 text-sm font-semibold">
                <span>Total</span>
                <span className="font-mono tabular-nums">
                  {formatRupiah(detail.total_amount)}
                </span>
              </p>
            </section>

            {detail.customer_note && (
              <div>
                <p className="mb-1 text-sm font-semibold">Catatan</p>
                <p className="rounded-xs bg-base-200 px-3 py-2 text-sm text-base-content/80 italic">
                  “{detail.customer_note}”
                </p>
              </div>
            )}

            {detail.status === "DIBATALKAN" && detail.cancel_reason && (
              <p
                role="status"
                className="rounded-xs bg-error/10 px-3 py-2 text-sm text-error"
              >
                Alasan batal: {detail.cancel_reason}
              </p>
            )}

            <section aria-label="Jejak perubahan status">
              <h3 className="mb-1 text-sm font-semibold">Jejak Status</h3>
              <ol className="space-y-2">
                {detail.status_logs?.map((log) => (
                  <li
                    key={log.id}
                    className="flex flex-col gap-0.5 rounded-xs border border-base-300 px-3 py-2 text-sm sm:flex-row sm:items-center sm:justify-between"
                  >
                    <span className="font-medium">
                      {log.from_status
                        ? `${STATUS_LABEL[log.from_status] ?? log.from_status} → ${
                            STATUS_LABEL[log.to_status] ?? log.to_status
                          }`
                        : `${STATUS_LABEL[log.to_status] ?? log.to_status} (pesanan dibuat)`}
                    </span>
                    <span className="text-xs text-base-content/50">
                      {log.changed_by?.name ?? "Sistem"} ·{" "}
                      {formatDateTime(log.changed_at)}
                    </span>
                  </li>
                ))}
              </ol>
            </section>
          </div>
        )}
      </div>
    </dialog>
  );
};

export default OrderDetailDialog;