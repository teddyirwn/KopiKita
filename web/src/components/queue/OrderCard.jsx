import { useState } from "react";
import { Copy, Phone } from "lucide-react";
import toast from "react-hot-toast";
import CancelOrderDialog from "./CancelOrderDialog";
import { NEXT_ACTION, canCancel } from "../../store/orderSelectors";
import { formatRupiah } from "../../utils/format";
import { useOrderStore } from "../../store/orderStore";

const STATUS_BADGE = {
  MENUNGGU: "badge-warning",
  DIPROSES: "badge-secondary",
  SIAP_DIAMBIL: "badge-success",
  SELESAI: "badge-neutral",
  DIBATALKAN: "badge-error",
};

const STATUS_LABEL = {
  MENUNGGU: "Menunggu",
  DIPROSES: "Diproses",
  SIAP_DIAMBIL: "Siap diambil",
  SELESAI: "Selesai",
  DIBATALKAN: "Dibatalkan",
};

const timeFormatter = new Intl.DateTimeFormat("id-ID", {
  hour: "2-digit",
  minute: "2-digit",
  hour12: false,
  timeZone: "Asia/Jakarta",
});

const formatTime = (iso) => (iso ? timeFormatter.format(new Date(iso)) : "—");

// FE-03: tombol terkunci ke transisi sah (BR-02) + pembatalan hanya di MENUNGGU (BR-01).
const OrderCard = ({ order }) => {
  const [confirmCancel, setConfirmCancel] = useState(false);
  const pendingOrderId = useOrderStore((state) => state.pendingOrderId);
  const setOrderStatus = useOrderStore((state) => state.setOrderStatus);

  const phone = order.customer?.phone_number;
  const customerName = order.customer?.name ?? "Pelanggan";
  const action = NEXT_ACTION[order.status];
  const pending = pendingOrderId === order.id;

  const run = async (status, cancelReason) => {
    const result = await setOrderStatus(order.id, status, cancelReason);
    toast[result.ok ? "success" : "error"](result.message);
  };

  const handleCancel = async (reason) => {
    await run("DIBATALKAN", reason);
    setConfirmCancel(false);
  };

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(phone);
      toast.success(`Nomor HP ${customerName} disalin.`);
    } catch {
      toast.error("Gagal menyalin nomor HP.");
    }
  };

  return (
    <article className="rounded-md border border-base-300 bg-base-100 p-3 shadow-[var(--kk-shadow-card)]">
      <div className="flex items-start justify-between gap-2">
        <p className="font-mono text-[28px] leading-none font-bold tracking-[0.14em] text-base-content">
          {order.pickup_code}
        </p>
        <span
          className={`badge badge-sm font-semibold ${
            STATUS_BADGE[order.status] ?? "badge-ghost"
          }`}
        >
          {STATUS_LABEL[order.status] ?? order.status}
        </span>
      </div>

      <p className="mt-1 text-xs font-semibold text-base-content/60">
        Masuk {formatTime(order.created_at)}
      </p>

      <div className="mt-2 flex flex-wrap items-center gap-x-2 gap-y-1 border-t border-base-300 pt-2 text-sm">
        <span className="font-semibold text-base-content">{customerName}</span>
        {phone && (
          <>
            <a
              href={`tel:${phone}`}
              className="link inline-flex items-center gap-1 font-mono text-xs text-secondary"
            >
              <Phone aria-hidden="true" size={14} />
              {phone}
            </a>
            <button
              type="button"
              onClick={handleCopy}
              className="btn btn-ghost btn-xs"
              aria-label={`Salin nomor HP ${customerName}`}
            >
              <Copy aria-hidden="true" size={14} />
              Salin
            </button>
          </>
        )}
      </div>

      <ul className="mt-2 space-y-1 text-sm">
        {order.items?.map((item) => (
          <li key={item.menu_id} className="flex justify-between gap-2">
            <span className="text-base-content/80">
              {item.menu_name_snapshot} × {item.quantity}
            </span>
            <span className="font-mono text-xs tabular-nums">
              {formatRupiah(item.subtotal)}
            </span>
          </li>
        ))}
      </ul>

      {order.customer_note && (
        <p className="mt-2 rounded-xs bg-base-200 px-2 py-1 text-xs text-base-content/80 italic">
          “{order.customer_note}”
        </p>
      )}

      <div className="mt-2 flex justify-between border-t border-base-300 pt-2 text-sm font-semibold">
        <span>Total</span>
        <span className="font-mono tabular-nums">
          {formatRupiah(order.total_amount)}
        </span>
      </div>

      {(action || canCancel(order.status)) && (
        <div className="mt-3 flex flex-col gap-2">
          {order.status === "SIAP_DIAMBIL" && (
            <p className="text-xs font-semibold text-base-content/70">
              Cocokkan kode{" "}
              <span className="font-mono font-bold">{order.pickup_code}</span>{" "}
              sebelum menyerahkan.
            </p>
          )}
          {action && (
            <button
              type="button"
              className="btn btn-primary w-full"
              disabled={pending}
              aria-busy={pending}
              aria-label={`${action.label} untuk pesanan ${order.pickup_code}`}
              onClick={() => run(action.to)}
            >
              {action.label}
            </button>
          )}
          {canCancel(order.status) && (
            <button
              type="button"
              className="btn btn-secondary w-full"
              disabled={pending}
              aria-label={`Batalkan pesanan ${order.pickup_code}`}
              onClick={() => setConfirmCancel(true)}
            >
              Batalkan
            </button>
          )}
        </div>
      )}

      <CancelOrderDialog
        open={confirmCancel}
        pickupCode={order.pickup_code}
        pending={pending}
        onClose={() => setConfirmCancel(false)}
        onConfirm={handleCancel}
      />
    </article>
  );
};

export default OrderCard;
