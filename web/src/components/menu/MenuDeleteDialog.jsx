import { useCallback } from "react";

// Konfirmasi hapus menu (FR-W05): pengganti window.confirm agar konsisten dengan dialog lain.
const MenuDeleteDialog = ({ open, menuName, pending, onClose, onConfirm }) => {
  if (!open) return null;

  return (
    <MenuDeleteBody
      menuName={menuName}
      pending={pending}
      onClose={onClose}
      onConfirm={onConfirm}
    />
  );
};

const MenuDeleteBody = ({ menuName, pending, onClose, onConfirm }) => {
  // Elemen <dialog> baru dibuat saat mount -> tampilkan sebagai modal di top layer.
  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="menu-delete-title"
      aria-describedby="menu-delete-desc"
      onClose={onClose}
      onClick={(event) => {
        // Klik area gelap di luar modal-box (target = dialog) menutup dialog.
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box">
        <h2 id="menu-delete-title" className="font-display text-xl font-semibold">
          Hapus menu?
        </h2>
        <p id="menu-delete-desc" className="mt-2 text-sm text-base-content/80">
          Menu <strong>{menuName}</strong> akan dihapus dari katalog. Pesanan
          lama tetap tersimpan dengan harga snapshot.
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
            className="btn btn-error"
            onClick={onConfirm}
            disabled={pending}
            aria-busy={pending}
          >
            {pending ? "Menghapus…" : "Ya, Hapus"}
          </button>
        </div>
      </div>
    </dialog>
  );
};

export default MenuDeleteDialog;
