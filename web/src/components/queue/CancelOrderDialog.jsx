import { useEffect, useRef, useState } from "react";

// FR-W03 / BR-01: konfirmasi + alasan sebelum barista membatalkan pesanan MENUNGGU.
const CancelOrderDialog = ({ open, pickupCode, pending, onClose, onConfirm }) => {
  const dialogRef = useRef(null);
  const [reason, setReason] = useState("");

  useEffect(() => {
    const dialog = dialogRef.current;
    if (!dialog) return;
    if (open && !dialog.open) {
      setReason("");
      dialog.showModal();
    }
    if (!open && dialog.open) dialog.close();
  }, [open]);

  const valid = reason.trim().length >= 5;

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
        <label className="mt-4 flex flex-col gap-1 text-sm">
          <span className="font-semibold">Alasan pembatalan</span>
          <textarea
            className="textarea textarea-bordered w-full"
            rows={3}
            value={reason}
            onChange={(event) => setReason(event.target.value)}
            placeholder="Mis. stok habis / pelanggan salah pilih outlet"
            maxLength={255}
            disabled={pending}
            autoFocus
          />
          <span className="text-xs text-base-content/60">Minimal 5 karakter.</span>
        </label>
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
            onClick={() => onConfirm(reason.trim())}
            disabled={pending || !valid}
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
