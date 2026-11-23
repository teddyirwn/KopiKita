import { Copy, Phone } from "lucide-react";
import toast from "react-hot-toast";
import { formatRupiah } from "../../store/orderSelectors";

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

// Kartu read-only; tombol ubah status menyusul di FE-03.
const OrderCard = ({ order }) => {
  const phone = order.customer?.phone_number;
  const customerName = order.customer?.name ?? "Pelanggan";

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
        <p className="font-mono text-[28px] leading-none font-bold tracking-[0.12em] text-base-content">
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
    </article>
  );
};

export default OrderCard;
