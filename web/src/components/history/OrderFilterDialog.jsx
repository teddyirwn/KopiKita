import { useCallback, useState } from "react";
import { X } from "lucide-react";
import { STATUS_OPTIONS } from "../../store/historySelectors";

// FE-07 / FR-W06: filter riwayat (tanggal, status, outlet) dalam dialog.
// Hanya di-mount saat terbuka, jadi draft filter selalu segar tanpa effect.
const OrderFilterDialog = ({ filters, outlets, isBarista, onClose, onApply }) => {
  const [draft, setDraft] = useState(() => ({
    date_from: filters.date_from,
    date_to: filters.date_to,
    status: filters.status,
    outlet_id: filters.outlet_id,
  }));

  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) => {
    const { value } = event.target;
    setDraft((prev) => ({ ...prev, [key]: value }));
  };

  const handleSubmit = (event) => {
    event.preventDefault();
    onApply(draft);
    onClose();
  };

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="order-filter-title"
      onClose={onClose}
      onClick={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <div className="modal-box">
        <div className="flex items-start justify-between gap-3">
          <h2
            id="order-filter-title"
            className="font-display text-xl font-semibold"
          >
            Filter Riwayat
          </h2>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={onClose}
            aria-label="Tutup filter"
          >
            <X aria-hidden="true" size={18} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="mt-2 space-y-3">
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Dari</span>
              <input
                type="date"
                value={draft.date_from}
                max={draft.date_to}
                onChange={setField("date_from")}
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Sampai</span>
              <input
                type="date"
                value={draft.date_to}
                min={draft.date_from}
                onChange={setField("date_to")}
                className="input w-full"
              />
            </label>
          </div>

          <label className="block">
            <span className="mb-1 block text-sm font-semibold">Status</span>
            <select
              value={draft.status}
              onChange={setField("status")}
              className="select w-full"
            >
              {STATUS_OPTIONS.map((option) => (
                <option key={option.value} value={option.value}>
                  {option.label}
                </option>
              ))}
            </select>
          </label>

          {!isBarista && (
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Outlet</span>
              <select
                value={draft.outlet_id}
                onChange={setField("outlet_id")}
                className="select w-full"
              >
                <option value="">Semua outlet</option>
                {outlets.map((outlet) => (
                  <option key={outlet.id} value={outlet.id}>
                    {outlet.name}
                  </option>
                ))}
              </select>
            </label>
          )}

          <div className="modal-action">
            <button type="button" className="btn btn-ghost" onClick={onClose}>
              Batal
            </button>
            <button type="submit" className="btn btn-primary">
              Terapkan
            </button>
          </div>
        </form>
      </div>
    </dialog>
  );
};

export default OrderFilterDialog;