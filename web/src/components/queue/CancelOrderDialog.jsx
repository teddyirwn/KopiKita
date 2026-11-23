import { useEffect, useRef } from "react";

// FR-W03 / BR-01: konfirmasi sebelum barista membatalkan pesanan MENUNGGU.
const CancelOrderDialog = ({ open, pickupCode, pending, onClose, onConfirm }) => {
  const dialogRef = useRef(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    if (!dialog) return;
    if (open && !dialog.open) dialog.showModal();
    if (!open && dialog.open) dialog.close();
  }, [open]);

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="cancel-order-title"
      onClose={onClose}
    >
      <div className="modal-box">
        <h2
          id="cancel-order-title"
          className="font-display text-xl font-semibold"
        >
          Batalkan pesanan?
        </h2>
        <p className="mt-2 text-sm text-base-content/80">
          Pesanan{" "}
          <span className="font-mono font-bold">{pickupCode}</span> akan
          berstatus <strong>Dibatalkan</strong> dan tidak bisa dikembalikan.
        </p>
        <div className="modal-action">
          <button
            type="button"
            className="btn btn-ghost"
            onClick={onClose}
            disabled={pending}
          >
            Kembali
          </button>
          <button
            type="button"
            className="btn btn-secondary"
            onClick={onConfirm}
            disabled={pending}
            aria-busy={pending}
          >
            {pending ? "Membatalkan…" : "Ya, Batalkan"}
          </button>
        </div>
      </div>
    </dialog>
  );
};

export default CancelOrderDialog;
